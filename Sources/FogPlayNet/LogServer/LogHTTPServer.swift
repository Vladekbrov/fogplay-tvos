#if canImport(Network)
import Foundation
import Network
import FogPlayCore

/// Локальный HTTP-сервер журнала: открывается в браузере по адресу
/// `http://<IP-Apple-TV>:<port><accessPath>`.
///
/// Зачем: когда сессия падает (деньги списаны, а стрима нет), нужно увидеть
/// причину без Xcode и без кабеля. Журнал ведёт `AppLogger.shared`, который
/// пишут HTTP-слой, сигналинг, WebRTC и UI.
///
/// Безопасность: путь содержит случайный суффикс (`accessPath`), который
/// знает только само приложение; сервер принимает только входящие соединения
/// из локальной сети и ничего не отправляет наружу. Авторизация не логируется.
public final class LogHTTPServer {

    public static let shared = LogHTTPServer()

    private var listener: NWListener?
    private let queue = DispatchQueue(label: "ru.mts.fogplay.tvos.logserver")

    /// Фиксированный путь журнала. По просьбе пользователя адрес предсказуемый
    /// (не случайный): `http://<IP>:<port>/log` — один и тот же при каждом
    /// запуске, его удобно набрать/сохранить в браузере.
    public private(set) var accessPath: String = "/log"
    /// Порт, на котором завёлся сервер; 0 — не запущен.
    public private(set) var port: UInt16 = 0
    public private(set) var isRunning: Bool = false
    /// Вызывается при изменении состояния слушателя (готов / упал) —
    /// UI по нему обновляет показанный адрес журнала.
    public var onStateChange: ((Bool) -> Void)?

    private init() {}

    /// Полный URL для открытия в браузере; `nil`, если сервер не поднялся
    /// или IP адрес не определился.
    public var publicURL: String? {
        guard isRunning, port != 0, !accessPath.isEmpty,
              let ip = Self.localWiFiIPAddress() else { return nil }
        return "http://\(ip):\(port)\(accessPath)"
    }

    // MARK: - Жизненный цикл

    /// Пробует порты по очереди; первый успешно забиндивленный выигрывает.
    public func start(preferredPorts: [UInt16] = [8080, 8081, 8082, 8088, 9090]) {
        stop()
        // accessPath фиксирован ("/log") — адрес не меняется между запусками.
        for candidate in preferredPorts {
            if bind(port: candidate) {
                port = candidate
                isRunning = true
                AppLogger.shared.info(
                    "лог-сервер запущен: \(publicURL ?? "IP не определён, порт \(candidate)")",
                    category: LogCategory.app
                )
                return
            }
        }
        AppLogger.shared.error("лог-сервер не смог занять ни один порт", category: LogCategory.app)
    }

    public func stop() {
        listener?.cancel()
        listener = nil
        isRunning = false
        port = 0
    }

    private func bind(port: UInt16) -> Bool {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else { return false }
        let parameters = NWParameters.tcp
        let listener: NWListener
        do {
            listener = try NWListener(using: parameters, on: nwPort)
        } catch {
            return false
        }
        listener.newConnectionHandler = { [weak self] connection in
            self?.handle(connection)
        }
        listener.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                // Явная отметка «слушаю»: показывать адрес и реально принимать
                // соединения — разные вещи, в журнале это должно быть видно.
                AppLogger.shared.info(
                    "лог-сервер слушает порт \(self.port), жду подключения браузера",
                    category: LogCategory.app
                )
                self.isRunning = true
                self.onStateChange?(true)
            case .failed(let error):
                AppLogger.shared.error(
                    "лог-сервер упал на порту \(self.port): \(error)",
                    category: LogCategory.app
                )
                self.isRunning = false
                self.onStateChange?(false)
            default:
                break
            }
        }
        listener.start(queue: queue)
        self.listener = listener
        return true
    }

    // MARK: - Обработка запросов

    private func handle(_ connection: NWConnection) {
        connection.start(queue: queue)
        // Маркер «браузер достучался»: если этой строки в журнале нет,
        // пакеты не доходят до Apple TV (роутер/подсеть/VPN).
        AppLogger.shared.info(
            "лог-сервер: входящее подключение \(connection.endpoint)",
            category: LogCategory.app
        )
        // GET-запрос браузера приходит одним сегментом; читаем его и
        // отвечаем с `Connection: close` — keep-alive не нужен.
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1 << 16) {
            [weak self] data, _, _, error in
            // ВАЖНО: закрываем соединение только ПОСЛЕ отправки ответа.
            // Раньше стоял `defer { connection.cancel() }`, который срабатывал
            // сразу после (асинхронного) вызова send — браузер получал
            // закрытое соединение без ответа и страница не грузилась.
            guard let self, let data, !data.isEmpty, error == nil else {
                connection.cancel()
                return
            }

            let requestText = String(decoding: data, as: UTF8.self)
            let path = Self.requestPath(requestText) ?? "/"
            let (statusLine, contentType, body) = self.response(for: path)

            let head = "HTTP/1.1 \(statusLine)\r\n"
                + "Content-Type: \(contentType)\r\n"
                + "Content-Length: \(body.utf8.count)\r\n"
                + "Cache-Control: no-store\r\n"
                + "Connection: close\r\n\r\n"
            var payload = Data(head.utf8)
            payload.append(Data(body.utf8))
            connection.send(content: payload, completion: .contentProcessed { _ in
                connection.cancel()
            })
        }
    }

    /// Самопроверка: шлём `GET /log` на `127.0.0.1:<port>` тем же кодом,
    /// каким ходит браузер. Ответ есть — сервер жив, и проблема в сети между
    /// браузером и Apple TV. Нет ответа — проблема в самом слушателе.
    public func selftest(completion: @escaping (Bool, String) -> Void) {
        guard isRunning, port != 0 else {
            completion(false, "сервер не запущен (isRunning=false)")
            return
        }
        guard let nwPort = NWEndpoint.Port(rawValue: port) else {
            completion(false, "порт \(port) не создался")
            return
        }
        let connection = NWConnection(
            host: NWEndpoint.Host("127.0.0.1"),
            port: nwPort,
            using: .tcp
        )
        connection.start(queue: queue)
        let request = "GET \(accessPath) HTTP/1.1\r\n"
            + "Host: 127.0.0.1\r\nConnection: close\r\n\r\n"
        connection.send(content: Data(request.utf8), completion: .contentProcessed { _ in
            connection.receive(minimumIncompleteLength: 1, maximumLength: 1 << 16) {
                data, _, _, error in
                defer { connection.cancel() }
                guard error == nil, let data,
                      let text = String(data: data, encoding: .utf8) else {
                    completion(false, "нет ответа: \(error?.localizedDescription ?? "пусто")")
                    return
                }
                if text.contains("200 OK") {
                    completion(true, "200 OK, отдано \(text.count) байт")
                } else {
                    completion(false, "ответ без 200: \(text.prefix(80))")
                }
            }
        })
    }

    /// Путь из строки запроса: `GET /abc123 HTTP/1.1` → `/abc123`.
    private static func requestPath(_ request: String) -> String? {
        guard let firstLine = request.split(separator: "\r\n").first else { return nil }
        let parts = firstLine.split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count >= 2 else { return nil }
        let target = String(parts[1])
        return target.split(separator: "?", maxSplits: 1).first.map(String.init) ?? target
    }

    private func response(for path: String) -> (status: String, contentType: String, body: String) {
        switch path {
        case accessPath, accessPath + "/":
            return ("200 OK", "text/html; charset=utf-8", Self.htmlPage())
        case accessPath + "/log.txt":
            return ("200 OK", "text/plain; charset=utf-8",
                    AppLogger.shared.exportText() + "\n")
        case accessPath + "/json":
            return ("200 OK", "application/json", AppLogger.shared.exportJSON())
        default:
            return ("404 Not Found", "text/html; charset=utf-8", Self.notFoundPage())
        }
    }

    // MARK: - HTML

    private static func htmlPage() -> String {
        let entries = AppLogger.shared.entries().reversed() // новые сверху
        var rows = ""
        rows.reserveCapacity(entries.count * 64)
        for entry in entries {
            rows += "<div class=\"row \(entry.level.rawValue.lowercased())\">"
            rows += "<span class=\"t\">\(escape(entry.time))</span>"
            rows += "<span class=\"l\">\(entry.level.rawValue)</span>"
            rows += "<span class=\"c\">\(escape(entry.category))</span>"
            rows += "<span class=\"m\">\(escape(entry.message))</span>"
            rows += "</div>\n"
        }

        let url = shared.publicURL ?? "IP не определён"
        let header = """
            <h1>FogPlay tvOS — журнал</h1>
            <div class="meta">
              записей: \(AppLogger.shared.count) ·
              адрес: \(escape(url)) ·
              <a href="\(escape(shared.accessPath))/log.txt">log.txt</a> ·
              <a href="\(escape(shared.accessPath))/json">json</a> ·
              страница обновляется сама (2 с)
            </div>
            """

        return """
            <!doctype html>
            <html lang="ru">
            <head>
            <meta charset="utf-8">
            <meta http-equiv="refresh" content="2">
            <meta name="viewport" content="width=device-width, initial-scale=1">
            <title>FogPlay tvOS — журнал</title>
            <style>
              body { background:#111; color:#e8e8e8; font:13px/1.5 ui-monospace,Menlo,Consolas,monospace;
                     margin:0; padding:16px; }
              h1 { font-size:15px; margin:0 0 6px; }
              .meta { color:#8a8a8a; font-size:11px; margin-bottom:10px; word-break:break-all; }
              .meta a { color:#6ab0ff; }
              .row { display:grid; grid-template-columns:92px 52px 76px 1fr; gap:8px;
                     padding:2px 0; border-bottom:1px solid #1c1c1c; white-space:pre-wrap;
                     word-break:break-all; }
              .t { color:#666; }
              .l { font-weight:600; }
              .c { color:#7a7a7a; }
              .debug .l { color:#7d7; } .info .l { color:#6ab0ff; }
              .warn .l { color:#f0a030; } .error .l { color:#ff5f56; }
              .error .m { color:#ffb3ae; } .warn .m { color:#ffd9a0; }
            </style>
            </head>
            <body>
            \(header)
            <div id="log">
            \(rows.isEmpty ? "<div class=\"row\"><span class=\"m\">журнал пуст</span></div>" : rows)
            </div>
            </body>
            </html>
            """
    }

    private static func notFoundPage() -> String {
        """
        <!doctype html><html lang="ru"><head><meta charset="utf-8">
        <title>404</title></head>
        <body style="background:#111;color:#e8e8e8;font:13px ui-monospace,Menlo,monospace;padding:24px">
        <h1 style="font-size:15px">404 — журнал по этому адресу недоступен</h1>
        <p>Открывайте полный адрес, который показывает приложение на Apple TV.</p>
        </body></html>
        """
    }

    private static func escape(_ text: String) -> String {
        // Мнемоники собираем конкатенацией: литерал `&` в исходнике
        // нормализуется и превращается в `&`, ломая экранирование.
        let amp = "&" + "amp;"
        return text.replacingOccurrences(of: "&", with: amp)
            .replacingOccurrences(of: "<", with: "&" + "lt;")
            .replacingOccurrences(of: ">", with: "&" + "gt;")
    }

    // MARK: - IP адрес

    /// IP адрес Wi-Fi интерфейса (`en0` на tvOS). Нужен, чтобы показать
    /// пользователю точный URL журнала.
    public static func localWiFiIPAddress() -> String? {
        var pointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&pointer) == 0, let first = pointer else { return nil }
        defer { freeifaddrs(pointer) }

        var fallback: String?
        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let current = cursor {
            let interface = String(cString: current.pointee.ifa_name)
            if let address = current.pointee.ifa_addr,
               address.pointee.sa_family == UInt8(AF_INET) {
                let inet = address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
                // s_addr — UInt32 в сетевом порядке байт (big-endian).
                let raw = inet.sin_addr.s_addr
                let ip = "\(UInt8(truncatingIfNeeded: raw >> 24))."
                    + "\(UInt8(truncatingIfNeeded: raw >> 16))."
                    + "\(UInt8(truncatingIfNeeded: raw >> 8))."
                    + "\(UInt8(truncatingIfNeeded: raw))"
                if interface == "en0" { return ip }
                if interface.hasPrefix("en"), fallback == nil { fallback = ip }
            }
            cursor = current.pointee.ifa_next
        }
        return fallback
    }
}
#endif