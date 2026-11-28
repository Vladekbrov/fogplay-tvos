import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import FogPlayCore

/// Выгрузка журнала в интернет.
///
/// Зачем: приставка и ПК часто оказываются в разных сетях (роутер с
/// изоляцией клиентов, VPN на ПК, разные подсети) — локальный лог-сервер
/// тогда недостижим, а интернет у приставки есть (игры грузятся). Приложение
/// POST-ит очищенный журнал на внешний сервис и показывает короткую ссылку;
/// ссылку открывает агент на ПК и читает журнал сам.
///
/// Приватность: перед выгрузкой маскируются токены, коды и телефоны —
/// наружу уходит только диагностическая часть журнала.
enum LogUploader {

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        return URLSession(configuration: config)
    }()

    // MARK: - Публичный вход

    static func upload(journal: String, completion: @escaping (Result<String, Error>) -> Void) {
        let text = sanitized(journal)
        postPasteRS(text) { result in
            switch result {
            case .success(let url):
                completion(.success(url))
            case .failure:
                postTelegraph(text) { result2 in
                    completion(result2)
                }
            }
        }
    }

    // MARK: - Сервисы

    /// paste.rs: POST текста → ответом приходит короткая ссылка.
    private static func postPasteRS(_ text: String,
                                    completion: @escaping (Result<String, Error>) -> Void) {
        guard let url = URL(string: "https://paste.rs") else {
            completion(.failure(UploadError.badURL)); return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("text/plain; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(text.utf8)
        session.dataTask(with: request) { data, response, error in
            if let error { completion(.failure(error)); return }
            guard let http = response as? HTTPURLResponse else {
                completion(.failure(UploadError.noResponse)); return
            }
            guard (200...299).contains(http.statusCode) else {
                completion(.failure(UploadError.http(http.statusCode))); return
            }
            if let data,
               let body = String(data: data, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
               body.hasPrefix("http") {
                completion(.success(body))
            } else if let location = http.value(forHTTPHeaderField: "Location"),
                      location.hasPrefix("http") {
                completion(.success(location))
            } else {
                completion(.failure(UploadError.noURL))
            }
        }.resume()
    }

    /// Telegra.ph: создаёт страницу с журналом в <pre>. Фолбэк, если paste.rs
    /// недоступен (страницы Telegra.ph живут долго и открываются в любом браузере).
    private static func postTelegraph(_ text: String,
                                      completion: @escaping (Result<String, Error>) -> Void) {
        guard let url = URL(string: "https://api.telegra.ph/createPage") else {
            completion(.failure(UploadError.badURL)); return
        }
        // Telegra.ph не любит очень большие страницы — берём хвост журнала
        // (свежие записи как раз нужны для диагностики).
        let payloadText: String
        if text.count > 60_000 {
            payloadText = "… earlier entries omitted …\n"
                + String(text.suffix(60_000))
        } else {
            payloadText = text
        }
        let content: [[String: Any]] = [["tag": "pre", "children": [payloadText]]]
        let body: [String: Any] = [
            "title": "FogPlay tvOS journal",
            "content": content
        ]
        guard let json = try? JSONSerialization.data(withJSONObject: body) else {
            completion(.failure(UploadError.badPayload)); return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = json
        session.dataTask(with: request) { data, response, error in
            if let error { completion(.failure(error)); return }
            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode) else {
                completion(.failure(UploadError.noResponse)); return
            }
            guard let data,
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let result = object["result"] as? [String: Any],
                  let pageURL = result["url"] as? String, pageURL.hasPrefix("http") else {
                completion(.failure(UploadError.noURL)); return
            }
            completion(.success(pageURL))
        }.resume()
    }

    // MARK: - Очистка

    /// Маскирует чувствительное в журнале: токены, коды подтверждения,
    /// телефоны. Номера сессий/заказов остаются — они нужны для диагностики.
    static func sanitized(_ text: String) -> String {
        var out = text
        // JSON-поля со секретами: {"access_token":"..."} и т.п.
        let jsonSecret = "(?i)(\"(?:access_token|refresh_token|id_token|token|api[_-]?key|secret|password|phone|msisdn|login)\"\\s*:\\s*\")[^\"]*(\")"
        out = out.replacingOccurrences(
            of: jsonSecret, options: .regularExpression,
            range: out.startIndex..<out.endIndex, with: "$1***$2")
        // Пары key=value / key: value в логах и форматах.
        let kvSecret = "(?i)((?:access[_-]?token|refresh[_-]?token|id[_-]?token|token|api[_-]?key|secret|password|otp|sms[_-]?code|confirmation[_-]?code|code)\\s*[:=]\\s*)[^\\s,&\"]+"
        out = out.replacingOccurrences(
            of: kvSecret, options: .regularExpression,
            range: out.startIndex..<out.endIndex, with: "$1***")
        // Authorization: Basic/Bearer <...>
        let auth = "(?i)(authorization\\s*[:=]\\s*(?:basic|bearer)\\s+)\\S+"
        out = out.replacingOccurrences(
            of: auth, options: .regularExpression,
            range: out.startIndex..<out.endIndex, with: "$1***")
        // Телефоны в любом виде: +7…, 7…, 8… (11 цифр с разделителями).
        let phone = "(?<![0-9])(?:\\+?7|8)[0-9][0-9\\s\\-()]{8,12}[0-9](?![0-9])"
        out = out.replacingOccurrences(
            of: phone, options: .regularExpression,
            range: out.startIndex..<out.endIndex, with: "***")
        return out
    }

    enum UploadError: Error, CustomStringConvertible {
        case badURL, noResponse, noURL, badPayload, http(Int)

        var description: String {
            switch self {
            case .badURL: return "неверный адрес сервиса"
            case .noResponse: return "сервис не ответил"
            case .noURL: return "сервис не вернул ссылку"
            case .badPayload: return "не удалось собрать запрос"
            case .http(let code): return "сервис ответил HTTP \(code)"
            }
        }
    }
}