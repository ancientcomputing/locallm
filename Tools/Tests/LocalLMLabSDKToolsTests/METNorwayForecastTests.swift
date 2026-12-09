import Foundation
import Testing
@testable import LocalLMLabSDKTools

// The weather tool's backup source (MET Norway), used when Open-Meteo's forecast server doesn't answer.

/// MET Norway's compact JSON for 2026-11-25 in Tokyo (UTC+9): six-hourly entries over three days.
private let metJSON: Data = {
    let hours = [
        ("2026-11-25T03:00:00Z", 12.0, "clearsky_day", 0.0), ("2026-11-25T09:00:00Z", 9.0, "fair_night", 0.0),
        ("2026-11-25T15:00:00Z", 6.0, "cloudy", 0.0), ("2026-11-25T21:00:00Z", 8.0, "lightrainshowers_day", 0.6),
        ("2026-11-26T03:00:00Z", 14.0, "rain", 2.1), ("2026-11-26T09:00:00Z", 10.0, "heavysnowandthunder", 0.0),
        ("2026-11-26T15:00:00Z", 4.0, "partlycloudy_night", 0.0),
    ]
    let series = hours.map { time, celsius, symbol, rain in
        """
        {"time":"\(time)","data":{"instant":{"details":{"air_temperature":\(celsius),"relative_humidity":44.0,"wind_speed":2.0}},\
        "next_1_hours":{"summary":{"symbol_code":"\(symbol)"},"details":{"precipitation_amount":\(rain)}}}}
        """
    }
    return Data("{\"properties\":{\"timeseries\":[\(series.joined(separator: ","))]}}".utf8)
}()

private let tokyo = TimeZone(identifier: "Asia/Tokyo")!
private let now = ISO8601DateFormatter().date(from: "2026-11-25T03:30:00Z")!

@Test func metNorwaysForecastReadsAsTheReportDoesInTheMacsUnits() throws {
    let text = try METNorwayForecast.report(from: metJSON, placeLabel: "Tokyo, Japan", timeZone: tokyo, fahrenheit: true,
                                            degree: "°F", windInMph: true, windLabel: "mph", hours: nil, now: now)
    // 12 °C is 54 °F; 2 m/s is 4 mph.
    #expect(text.hasPrefix("Weather in Tokyo, Japan: Clear sky, 54°F, 44% humidity, wind 4 mph."))
    // Days in Tokyo's time (UTC+9): Wednesday has 12:00 (12 °C) and 18:00 (9 °C); 00:00 (6 °C) is Thursday's.
    #expect(text.contains("7-day forecast:"))
    #expect(text.contains("Wed: Clear sky, high 54°F, low 48°F"))
    #expect(text.contains("Thu: Rain, high 57°F, low 43°F"))
    #expect(text.hasSuffix("(Forecast from MET Norway: Open-Meteo didn't answer.)"))
    #expect(!text.contains("feels like"))
}

@Test func metNorwaysHourlyLinesAndCelsius() throws {
    let text = try METNorwayForecast.report(from: metJSON, placeLabel: "Tokyo", timeZone: tokyo, fahrenheit: false,
                                            degree: "°C", windInMph: false, windLabel: "km/h", hours: 3, now: now)
    #expect(text.contains("12°C"))
    #expect(text.contains("wind 7 km/h"))
    #expect(text.contains("Next 3 hours (local time there):"))
    #expect(text.contains("Wed 12:00: 12°C, Clear sky"))
    #expect(text.contains("Thu 00:00: 6°C, Overcast"))
    #expect(!text.contains("Thu 06:00"))   // a fourth hour
    let four = try METNorwayForecast.report(from: metJSON, placeLabel: "Tokyo", timeZone: tokyo, fahrenheit: false,
                                            degree: "°C", windInMph: false, windLabel: "km/h", hours: 4, now: now)
    #expect(four.contains("Thu 06:00: 8°C, rain 0.6 mm, Light rain showers"))
}

@Test func metNorwaySymbolsReadAsConditions() {
    #expect(METNorwayForecast.condition("clearsky_day") == "Clear sky")
    #expect(METNorwayForecast.condition("partlycloudy_night") == "Partly cloudy")
    #expect(METNorwayForecast.condition("lightrainshowers_day") == "Light rain showers")
    #expect(METNorwayForecast.condition("rain") == "Rain")
    #expect(METNorwayForecast.condition("heavysnowandthunder") == "Heavy snow and thunder")
    #expect(METNorwayForecast.condition("sleetshowersandthunder_day") == "Sleet showers and thunder")
    #expect(METNorwayForecast.condition("fog") == "Fog")
}

/// Answers by host: Open-Meteo's geocoding, Open-Meteo's forecast (timed out), MET Norway's forecast.
final class WeatherHostsProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var forecastFails = true
    nonisolated(unsafe) static var metUserAgent: String?
    nonisolated(unsafe) static var hosts: [String] = []

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let host = request.url?.host ?? ""
        Self.hosts.append(host)
        func reply(_ body: Data) {
            client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                                cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: body)
            client?.urlProtocolDidFinishLoading(self)
        }
        switch host {
        case "geocoding-api.open-meteo.com":
            reply(Data(#"{"results":[{"name":"Tokyo","latitude":35.6895,"longitude":139.69171,"country":"Japan","timezone":"Asia/Tokyo"}]}"#.utf8))
        case "api.open-meteo.com" where Self.forecastFails:
            client?.urlProtocol(self, didFailWithError: URLError(.timedOut))
        case "api.met.no":
            Self.metUserAgent = request.value(forHTTPHeaderField: "User-Agent")
            reply(metJSON)
        default:
            client?.urlProtocol(self, didFailWithError: URLError(.cannotFindHost))
        }
    }
    override func stopLoading() {}
}

@Suite(.serialized) struct WeatherFallbackTests {
    @Test func whenOpenMeteosForecastDoesntAnswerMETNorwayDoes() async throws {
        let saved = WeatherFetch.session
        defer { WeatherFetch.session = saved }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [WeatherHostsProtocol.self]
        WeatherFetch.session = URLSession(configuration: configuration)
        WeatherHostsProtocol.forecastFails = true
        WeatherHostsProtocol.hosts = []

        let text = await WeatherTool.report(location: "Tokyo", hours: nil)
        #expect(text.hasPrefix("Weather in Tokyo, Japan: "))
        #expect(text.contains("MET Norway"))
        #expect(WeatherHostsProtocol.hosts.first == "geocoding-api.open-meteo.com")
        #expect(WeatherHostsProtocol.hosts.filter { $0 == "api.open-meteo.com" }.count == 2)   // the first try and its retry
        #expect(WeatherHostsProtocol.hosts.last == "api.met.no")
        #expect(WeatherHostsProtocol.metUserAgent == METNorwayForecast.userAgent)
    }
}
