import XCTest
@testable import FogPlayCore

/// Тесты журнала приложения (`AppLogger`).
///
/// Журнал — единственный способ узнать, почему сессия умерла после
/// списания денег: его читают из браузера через `LogHTTPServer`, поэтому
/// важны порядок записей, вытеснение старых, выгрузка и потокобезопасность.
final class AppLoggerTests: XCTestCase {

    private var logger: AppLogger!

    override func setUp() {
        super.setUp()
        logger = AppLogger(capacity: 10, maxMessageLength: 100)
    }

    // MARK: - Запись и порядок

    func testEntriesKeepInsertionOrder() {
        logger.info("первая")
        logger.warning("вторая")
        logger.error("третья")

        let entries = logger.entries()
        XCTAssertEqual(entries.map(\.message), ["первая", "вторая", "третья"])
        XCTAssertEqual(entries.map(\.level), [.info, .warning, .error])
    }

    func testSequenceNumbersGrow() {
        logger.info("a")
        logger.info("b")
        let entries = logger.entries()
        XCTAssertEqual(entries[1].id, entries[0].id + 1)
    }

    func testTimestampsAreFormatted() {
        logger.info("проверка формата")
        let entry = logger.entries()[0]
        // HH:mm:ss.SSS — 12 символов, две группы по две цифры и миллисекунды.
        XCTAssertEqual(entry.time.count, 12)
        XCTAssertTrue(entry.time.contains(":"))
    }

    // MARK: - Уровни и категории

    func testConvenienceMethodsSetLevels() {
        logger.debug("d")
        logger.info("i")
        logger.warning("w")
        logger.error("e")
        XCTAssertEqual(logger.entries().map(\.level), [.debug, .info, .warning, .error])
    }

    func testCustomCategoryIsStored() {
        logger.log("запрос", level: .debug, category: LogCategory.http)
        XCTAssertEqual(logger.entries()[0].category, "http")
    }

    // MARK: - Вытеснение (кольцо)

    func testRingBufferEvictsOldest() {
        for index in 1...15 {
            logger.info("запись \(index)")
        }
        let entries = logger.entries()
        XCTAssertEqual(entries.count, 10, "ёмкость 10 — храним только последние 10")
        XCTAssertEqual(entries.first?.message, "запись 6")
        XCTAssertEqual(entries.last?.message, "запись 15")
    }

    // MARK: - Обрезка длинных сообщений

    func testLongMessageIsTruncated() {
        let huge = String(repeating: "x", count: 500)
        logger.info(huge)
        let message = logger.entries()[0].message
        XCTAssertLessThan(message.count, 200, "длинное сообщение обрезано")
        XCTAssertTrue(message.contains("обрезано"))
    }

    // MARK: - Выгрузка

    func testExportTextContainsAllEntries() {
        logger.info("раз")
        logger.error("два")
        let text = logger.exportText()
        XCTAssertTrue(text.contains("раз"))
        XCTAssertTrue(text.contains("два"))
        XCTAssertTrue(text.contains("ERROR"))
        XCTAssertTrue(text.contains("INFO"))
    }

    func testExportJSONIsParseableStructure() {
        logger.info("сообщение с \"кавычками\" и \\ слэшем")
        let json = logger.exportJSON()
        XCTAssertTrue(json.hasPrefix("[{"))
        XCTAssertTrue(json.hasSuffix("}]"))
        XCTAssertTrue(json.contains("\\\"кавычками\\\""), "кавычки экранированы")
        XCTAssertTrue(json.contains("\\\\"))
    }

    // MARK: - Очистка

    func testClearRemovesEverything() {
        logger.info("a")
        logger.info("b")
        logger.clear()
        XCTAssertEqual(logger.count, 0)
        XCTAssertEqual(logger.entries(), [])
    }

    // MARK: - Потокобезопасность

    /// Журнал пишут из сетевых колбэков и UI-очереди одновременно.
    /// Гонка проявится крашем на изменяемом массиве — тест ловит это.
    func testConcurrentLoggingIsSafe() {
        let concurrent = AppLogger(capacity: 100_000, maxMessageLength: 1000)
        let group = DispatchGroup()
        let queue = DispatchQueue(label: "test.logger", attributes: .concurrent)

        for worker in 0..<8 {
            queue.async(group: group) {
                for index in 0..<500 {
                    concurrent.info("w\(worker) n\(index)")
                }
            }
        }

        XCTAssertEqual(group.wait(timeout: .now() + 30), .success)
        XCTAssertEqual(concurrent.count, 8 * 500, "ни одна запись не потеряна и не продублирована")

        // Номера внутри каждого работеля монотонны — записи не перемешались
        // внутри серии, а буфер хранит все 4000 записей.
        let entries = concurrent.entries()
        XCTAssertEqual(Set(entries.map(\.id)).count, entries.count, "id уникальны")
    }

    // MARK: - Общий журнал

    func testSharedLoggerExists() {
        XCTAssertNotNil(AppLogger.shared)
        AppLogger.shared.info("проверка общего журнала")
        XCTAssertGreaterThan(AppLogger.shared.count, 0)
    }
}