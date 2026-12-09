import Foundation
import Testing
@testable import LocalLMLabSDKTools

/// Replies from a script, one per request, counting requests.
final class ScriptedProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var replies: [Result<Int, URLError>] = []
    nonisolated(unsafe) static var requests = 0

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.requests += 1
        let reply = Self.replies.isEmpty ? .success(200) : Self.replies.removeFirst()
        switch reply {
        case .success(let status):
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data("{}".utf8))
            client?.urlProtocolDidFinishLoading(self)
        case .failure(let error):
            client?.urlProtocol(self, didFailWithError: error)
        }
    }
    override func stopLoading() {}
}

/// The weather tool's Open-Meteo GETs: a timed-out or dropped connection is retried once, nothing else is.
@Suite(.serialized) struct WeatherFetchTests {
    let url = URL(string: "https://api.open-meteo.com/v1/forecast")!
    let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ScriptedProtocol.self]
        return URLSession(configuration: configuration)
    }()

    func script(_ replies: [Result<Int, URLError>]) {
        ScriptedProtocol.replies = replies
        ScriptedProtocol.requests = 0
    }

    @Test func timeoutThenSuccessRetries() async throws {
        script([.failure(URLError(.timedOut)), .success(200)])
        let data = try await WeatherFetch.data(from: url, started: Date(), session: session)
        #expect(data == Data("{}".utf8))
        #expect(ScriptedProtocol.requests == 2)
    }

    @Test func twoTimeoutsGiveUpWithAPlainReason() async throws {
        script([.failure(URLError(.timedOut)), .failure(URLError(.timedOut))])
        let error = await #expect(throws: WeatherFetch.Failure.self) {
            try await WeatherFetch.data(from: url, started: Date(), session: session)
        }
        #expect(error?.errorDescription?.contains("didn't respond in time") == true)
        #expect(ScriptedProtocol.requests == 2)
    }

    @Test func noInternetIsNotRetried() async throws {
        script([.failure(URLError(.notConnectedToInternet))])
        await #expect(throws: URLError.self) {
            try await WeatherFetch.data(from: url, started: Date(), session: session)
        }
        #expect(ScriptedProtocol.requests == 1)
    }

    @Test func serverErrorRetriedOnceClientErrorNot() async throws {
        script([.success(503), .success(200)])
        _ = try await WeatherFetch.data(from: url, started: Date(), session: session)
        #expect(ScriptedProtocol.requests == 2)

        script([.success(404)])
        await #expect(throws: WeatherFetch.Failure.self) {
            try await WeatherFetch.data(from: url, started: Date(), session: session)
        }
        #expect(ScriptedProtocol.requests == 1)
    }

    @Test func noRetryWhenTheBudgetIsSpent() async throws {
        script([.failure(URLError(.timedOut)), .success(200)])
        await #expect(throws: WeatherFetch.Failure.self) {
            try await WeatherFetch.data(from: url, started: Date().addingTimeInterval(-15), session: session)
        }
        #expect(ScriptedProtocol.requests == 1)
    }
}
