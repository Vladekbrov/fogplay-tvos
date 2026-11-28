import Foundation
import FogPlayCore

#if canImport(Darwin)
import Darwin
#endif

// MARK: - Хранилище обработчика сигнала
//
// ВАЖНО: все переменные ниже инициализируются тривиально (литералы и `nil`),
// поэтому чтение их из обработчика сигнала не запускает отложенную
// инициализацию (`swift_once`) и не берёт замков. Буфер, массив адресов и
// дескриптор файла выделяются один раз в `CrashReporter.install()` — в
// обычном контексте, где `malloc` допустим. В самом обработчике аллокаций
// нет: только запись в предвыделенный буфер и `write()` в предоткрытый
// дескриптор.

private var crashBuffer: UnsafeMutableRawPointer?
private var crashFrames: UnsafeMutablePointer<UnsafeMutableRawPointer?>?
private var crashFileHandle: FileHandle?
private var crashFileFD: Int32 = -1
private var crashBufferCapacity = 0
private var crashFrameLimit = 0
private var crashReporterInstalled = false

/// Перехват фатальных сбоев приложения.
///
/// Зачем: приложение падало молча. Процесс умирал вместе с журналом —
/// `AppLogger` держит записи только в памяти — и причину сбоя было негде
/// посмотреть: ни в браузере, ни в выгрузке журнала. Этот тип перехватывает
/// необработанные Objective-C-исключения и сигналы процесса, дописывает
/// диагностику в `Library/Caches/crashlog.txt` в песочнице приложения, а при
/// следующем запуске `SessionController` переносит файл в журнал — и он
/// уезжает наружу вместе с кнопкой «Выгрузить журнал».
///
/// Обработчик сигнала работает в асинхронно-сигнальном контексте: ни
/// `malloc`, ни Objective-C, ни замков. В журнал (`AppLogger`) из обработчика
/// сигнала не пишем вообще — `AppLogger` держит `NSLock`, и сбой внутри
/// логгера превратился бы в deadlock вместо записи на диск.
enum CrashReporter {

    // MARK: - Файл сбоя

    /// Имя файла в `Library/Caches`: каталог переживает перезапуск
    /// приложения, в отличие от `tmp`.
    static let crashFileName = "crashlog.txt"

    /// Путь к файлу сбоя. Вычисляется только в обычном контексте (не из
    /// обработчика сигнала) — `FileManager` аллоцирует.
    static var crashFileURL: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent(crashFileName)
    }

    /// Сигналы, после которых пишем запись и даём процессу умереть штатно.
    /// SIGILL/SIGTRAP/SIGABRT ловят и проверки Swift (`precondition`,
    /// выход за границы массива, `fatalError`), SIGSEGV/SIGBUS/SIGFPE —
    /// ошибки памяти и обращений к памяти.
    static let crashSignals: [Int32] = [SIGILL, SIGABRT, SIGFPE, SIGBUS, SIGSEGV, SIGTRAP]

    /// Сколько строк файла сбоя переносим в журнал: журнал — кольцо на
    /// 3000 записей, забивать его одним сбоем нельзя.
    private static let ingestLineLimit = 200

    // MARK: - Установка

    /// Ставит обработчик исключений и сигналов. Идемпотентна.
    static func install() {
        guard !crashReporterInstalled else { return }
        crashReporterInstalled = true

        crashBufferCapacity = 4096
        crashFrameLimit = 64
        crashBuffer = UnsafeMutableRawPointer.allocate(
            byteCount: crashBufferCapacity, alignment: 16)
        crashFrames = UnsafeMutablePointer<UnsafeMutableRawPointer?>.allocate(
            capacity: crashFrameLimit)

        // Сначала забираем запись о прошлом сбое в журнал, и только потом
        // открываем файл на дозапись: иначе открытие перетрёт файл, который
        // ещё не прочитан.
        ingestPreviousCrash()
        openCrashFile()

        NSSetUncaughtExceptionHandler(handleException)

        for signalNumber in crashSignals {
            signal(signalNumber, crashSignalHandler)
        }
        // Сетевое приложение пишет в сокеты, которые сервер может закрыть
        // раньше нас: SIGPIPE по умолчанию убивает процесс. Он должен
        // игнорироваться, а не приводить к падению приложения.
        signal(SIGPIPE, SIG_IGN)

        AppLogger.shared.info(
            "crash reporter: перехват установлен (файл \(crashFileName), fd \(crashFileFD),"
            + " сигналы \(crashSignals.count))",
            category: LogCategory.app
        )
    }

    // MARK: - Перенос файла сбоя в журнал

    /// Переносит накопившийся файл сбоя в журнал и удаляет его.
    ///
    /// Вызывается на каждом запуске: файл остаётся от прошлого (умершего)
    /// запуска, а журнал — нет, поэтому без этого переноса сбой снова был бы
    /// невидим и в браузере, и в выгрузке.
    static func ingestPreviousCrash() {
        let url = crashFileURL
        guard let data = FileManager.default.contents(atPath: url.path), !data.isEmpty else {
            return
        }
        let text = String(decoding: data, as: UTF8.self)
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        AppLogger.shared.error(
            "=== предыдущий запуск завершился сбоем (\(lines.count) строк,"
            + " файл \(url.path)) ===",
            category: LogCategory.app
        )
        for line in lines.prefix(ingestLineLimit) {
            AppLogger.shared.error("crash | \(line)", category: LogCategory.app)
        }
        if lines.count > ingestLineLimit {
            AppLogger.shared.error(
                "crash | … обрезано, всего \(lines.count) строк",
                category: LogCategory.app
            )
        }

        try? FileManager.default.removeItem(at: url)
        // Дескриптор указывал на удалённый файл — открываем заново, иначе
        // следующая запись уйдёт в пустоту.
        if crashReporterInstalled {
            openCrashFile()
        }
    }

    /// Открывает файл сбоя на дозапись. Вызывается только из обычного
    /// контекста: `FileHandle` и `FileManager` аллоцируют.
    private static func openCrashFile() {
        crashFileHandle = nil
        crashFileFD = -1

        let url = crashFileURL
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(
                atPath: url.path,
                contents: nil,
                attributes: [.posixPermissions: 0o600]
            )
        }
        guard let handle = try? FileHandle(forWritingTo: url) else {
            AppLogger.shared.error(
                "crash reporter: не удалось открыть \(url.path) — сбои не запишутся",
                category: LogCategory.app
            )
            return
        }
        // Дозапись: смещение файлового дескриптора — общее с `write()`,
        // поэтому запись из обработчика сигнала тоже окажется в конце.
        handle.seekToEndOfFile()
        crashFileHandle = handle
        crashFileFD = handle.fileDescriptor
    }

    /// Прикрепляет текст к файлу сбоя (обычный контекст: исключение,
    /// инициализация). Тот же дескриптор, что и у обработчика сигнала.
    static func appendToCrashFile(_ text: String) {
        guard crashFileFD >= 0, !text.isEmpty else { return }
        let data = Data(text.utf8)
        data.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            writeAll(crashFileFD, base, data.count)
        }
    }
}

// MARK: - Необработанное Objective-C-исключение

/// Необработанное исключение: это обычный unwind-контекст (не сигнал),
/// поэтому можно и журнал, и файл. Порядок важен — файл пишем первым:
/// если исключение прилетело внутри `AppLogger`, его `NSLock` занят и
/// повторный вход в логгер повесит процесс.
private func handleException(_ exception: NSException) {
    let reason = exception.reason ?? "nil"
    let stack = exception.callStackSymbols ?? []

    var text = "=== FogPlayTV: необработанное NSException ===\n"
    text += "name: \(exception.name.rawValue)\n"
    text += "reason: \(reason)\n"
    text += "callStackSymbols (\(stack.count)):\n"
    for frame in stack {
        text += "  \(frame)\n"
    }
    text += "=== end ===\n"

    CrashReporter.appendToCrashFile(text)
    AppLogger.shared.error(
        "CRASH: необработанное исключение \(exception.name.rawValue) — \(reason)",
        category: LogCategory.app
    )
}

// MARK: - Обработчик сигнала

/// Обработчик сигнала. Здесь нельзя ничего, кроме записи в предвыделенный
/// буфер и `write()` в предоткрытый дескриптор: ни `malloc`, ни Objective-C,
/// ни замков — иначе обработчик либо подопрёт мёртвый процесс, либо упадёт
/// повторно. По окончании возвращаем сигналу поведение по умолчанию и
/// поднимаем его снова: процесс завершается так же, как и без перехвата,
/// но запись о сбое уже на диске.
private func crashSignalHandler(_ signal: Int32) {
    guard let buffer = crashBuffer, let frames = crashFrames else {
        // Буфер не выделен (сбой произошёл раньше install) — просто даём
        // процессу умереть штатно.
        terminateAsBefore(signal)
        return
    }

    var length = 0
    appendCString("=== FogPlayTV: сигнал ", to: buffer, length: &length, capacity: crashBufferCapacity)
    appendDecimal(signal, to: buffer, length: &length, capacity: crashBufferCapacity)
    appendCString(" ===\n", to: buffer, length: &length, capacity: crashBufferCapacity)

    let frameCount = backtrace(frames, Int32(crashFrameLimit))
    appendCString("backtrace (", to: buffer, length: &length, capacity: crashBufferCapacity)
    appendDecimal(frameCount, to: buffer, length: &length, capacity: crashBufferCapacity)
    appendCString(" кадров):\n", to: buffer, length: &length, capacity: crashBufferCapacity)

    var index: Int32 = 0
    while index < frameCount {
        appendCString("  #", to: buffer, length: &length, capacity: crashBufferCapacity)
        appendDecimal(index, to: buffer, length: &length, capacity: crashBufferCapacity)
        appendCString(" 0x", to: buffer, length: &length, capacity: crashBufferCapacity)
        let frame = frames[Int(index)]
        let address = frame.map { UInt(bitPattern: UnsafeRawPointer($0)) } ?? 0
        appendHex(address, to: buffer, length: &length, capacity: crashBufferCapacity)
        appendCString("\n", to: buffer, length: &length, capacity: crashBufferCapacity)
        index += 1
    }

    appendCString("=== end ===\n", to: buffer, length: &length, capacity: crashBufferCapacity)

    if crashFileFD >= 0 {
        writeAll(crashFileFD, buffer, length)
    } else {
        // Файл не открылся — хотя бы консоль устройства.
        writeAll(STDERR_FILENO, buffer, length)
    }

    terminateAsBefore(signal)
}

/// Возвращает сигналу поведение по умолчанию и поднимает его повторно.
private func terminateAsBefore(_ signalNumber: Int32) {
    signal(signalNumber, SIG_DFL)
    raise(signalNumber)
}

// MARK: - Асинхронно-сигнальное форматирование

/// Дописывает один байт, не выходя за границы буфера.
private func appendByte(_ byte: UInt8,
                        to buffer: UnsafeMutableRawPointer,
                        length: inout Int,
                        capacity: Int) {
    guard length < capacity else { return }
    buffer.storeBytes(of: byte, toByteOffset: length, as: UInt8.self)
    length += 1
}

/// Дописывает ASCII-литерал. Строковый литерал превращается в указатель на
/// статическую память — аллокаций нет.
private func appendCString(_ text: UnsafePointer<CChar>,
                           to buffer: UnsafeMutableRawPointer,
                           length: inout Int,
                           capacity: Int) {
    var index = 0
    while text[index] != 0 && length < capacity {
        appendByte(UInt8(bitPattern: text[index]), to: buffer, length: &length, capacity: capacity)
        index += 1
    }
}

/// Дописывает десятичное число. Все локальные значения — на стеке.
private func appendDecimal(_ value: Int32,
                           to buffer: UnsafeMutableRawPointer,
                           length: inout Int,
                           capacity: Int) {
    if value == 0 {
        appendByte(0x30, to: buffer, length: &length, capacity: capacity)
        return
    }
    let negative = value < 0
    var magnitude: Int64 = negative ? -Int64(value) : Int64(value)
    if magnitude < 0 { magnitude = Int64.max } // Int32.min
    var divisor: Int64 = 1
    while magnitude / divisor >= 10 { divisor *= 10 }
    if negative {
        appendByte(0x2D, to: buffer, length: &length, capacity: capacity)
    }
    while divisor > 0 {
        let digit = magnitude / divisor
        appendByte(UInt8(0x30 + Int(digit)), to: buffer, length: &length, capacity: capacity)
        magnitude -= digit * divisor
        divisor /= 10
    }
}

/// Дописывает шестнадцатеричный адрес (без ведущих нулей).
private func appendHex(_ value: UInt,
                       to buffer: UnsafeMutableRawPointer,
                       length: inout Int,
                       capacity: Int) {
    var started = false
    var shift = UInt(MemoryLayout<UInt>.size * 8 - 4)
    while true {
        let nibble = (value >> shift) & 0xF
        if nibble != 0 || started || shift == 0 {
            started = true
            let char: UInt8 = nibble < 10
                ? UInt8(0x30 + Int(nibble))
                : UInt8(0x61 + Int(nibble) - 10)
            appendByte(char, to: buffer, length: &length, capacity: capacity)
        }
        if shift == 0 { break }
        shift -= 4
    }
}

/// Пишет буфер в дескриптор до победного (короткие записи возможны).
private func writeAll(_ fd: Int32, _ base: UnsafeRawPointer, _ length: Int) {
    var written = 0
    while written < length {
        let result = write(fd, base.advanced(by: written), length - written)
        if result <= 0 { return }
        written += result
    }
}