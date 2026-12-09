import Foundation

/// Open-Meteo's GETs for the weather tool, with a short timeout and one retry. Its forecast server sometimes takes
/// 20 seconds or more to accept a connection, then answers at once on the next try (2026-11-24); with
/// `URLSession.shared` (60 seconds, no retry) the tool sat for a minute and failed, and the model waited on it.
/// A timeout or dropped connection is retried once; anything else (no internet, a bad reply) isn't. The whole
/// lookup stays under `budget`. Mirrored in Core and Tools (each package's WeatherTool uses its own copy).
enum WeatherFetch {
    static let attemptTimeout: TimeInterval = 8
    static let budget: TimeInterval = 20

    /// Tests swap it for one with a scripted URLProtocol.
    nonisolated(unsafe) static var session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = attemptTimeout
        configuration.timeoutIntervalForResource = attemptTimeout + 2
        configuration.waitsForConnectivity = false
        return URLSession(configuration: configuration)
    }()

    struct Failure: Error, LocalizedError {
        let errorDescription: String?
    }

    /// The body of a 2xx reply. `started` is when the tool call began, shared by its geocode and forecast GETs.
    static func data(from url: URL, started: Date, session: URLSession = session) async throws -> Data {
        try await data(for: URLRequest(url: url), started: started, budget: budget, session: session)
    }

    /// The same for a request with headers of its own, within `budget` seconds of `started`.
    static func data(for request: URLRequest, started: Date, budget: TimeInterval,
                     session: URLSession = session) async throws -> Data {
        var attempt = 0
        while true {
            attempt += 1
            do {
                let (data, response) = try await session.data(for: request)
                let status = (response as? HTTPURLResponse)?.statusCode ?? 200
                if (500...599).contains(status), attempt == 1, canRetry(started, budget) { continue }
                guard (200...299).contains(status) else {
                    throw Failure(errorDescription: "the weather service answered with HTTP \(status)")
                }
                return data
            } catch let error as URLError where retryable(error) {
                if attempt == 1, canRetry(started, budget) { continue }
                throw Failure(errorDescription: error.code == .timedOut
                              ? "the weather service didn't respond in time; it may be busy, so try again in a minute"
                              : "couldn't reach the weather service (\(error.localizedDescription))")
            }
        }
    }

    static func retryable(_ error: URLError) -> Bool {
        [.timedOut, .cannotConnectToHost, .networkConnectionLost, .cannotFindHost, .dnsLookupFailed, .secureConnectionFailed]
            .contains(error.code)
    }

    /// Room for one more full attempt within the budget.
    private static func canRetry(_ started: Date, _ budget: TimeInterval) -> Bool {
        Date().timeIntervalSince(started) + attemptTimeout <= budget
    }
}
