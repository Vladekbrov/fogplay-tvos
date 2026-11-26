import Foundation
import FogPlayCore

#if canImport(Darwin)

/// HTTP-транспорт на URLSession (tvOS/iOS/macOS/Linux).
///
/// Реализация протокола `APITransport` из `FogPlayCore`.
public final class URLSessionTransport: APITransport {
    private let session: URLSession
    private let timeout: TimeInterval

    public init(session: URLSession = .shared, timeout: TimeInterval = 30) {
        self.session = session
        self.timeout = timeout
    }

    public func data(for request: APIRequest) async throws -> (Data, URLResponse) {
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method.rawValue
        urlRequest.timeoutInterval = timeout
        for (name, value) in request.headers {
            urlRequest.setValue(value, forHTTPHeaderField: name)
        }
        urlRequest.httpBody = request.body
        return try await session.data(for: urlRequest)
    }
}

#endif