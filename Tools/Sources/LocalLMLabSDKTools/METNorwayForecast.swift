import Foundation

/// The weather tool's second source: MET Norway's Locationforecast (api.met.no, free, no key), asked only when
/// Open-Meteo's forecast server doesn't answer — it timed out four times in six on 2026-11-24 while its geocoding
/// server answered every time, so the place is still found by Open-Meteo and only the coordinates go to MET Norway.
/// The report reads as Open-Meteo's does, less "feels like" (not in MET's compact forecast).
/// Mirrored in Core and Tools (each package's WeatherTool uses its own copy).
enum METNorwayForecast {
    /// MET Norway's terms ask every client to identify itself in its User-Agent; generic ones may be refused. A host
    /// can name itself (and a contact) instead.
    nonisolated(unsafe) static var userAgent = "LocalLMLabSDK-weather/3.1"
    /// Its own budget: it runs after Open-Meteo has used up the call's.
    static let budget: TimeInterval = 12

    struct Response: Decodable {
        struct Properties: Decodable { var timeseries: [Entry] }
        struct Entry: Decodable {
            var time: String
            var data: EntryData
        }
        struct EntryData: Decodable {
            struct Instant: Decodable { var details: Details }
            struct Details: Decodable {
                var air_temperature: Double?
                var relative_humidity: Double?
                var wind_speed: Double?
            }
            struct Period: Decodable {
                struct Summary: Decodable { var symbol_code: String }
                struct PeriodDetails: Decodable { var precipitation_amount: Double? }
                var summary: Summary?
                var details: PeriodDetails?
            }
            var instant: Instant
            var next_1_hours: Period?
            var next_6_hours: Period?
            var next_12_hours: Period?
        }
        var properties: Properties
    }

    /// The forecast for a place found by geocoding, as the weather tool's report.
    static func report(latitude: Double, longitude: Double, placeLabel: String, timeZone: TimeZone,
                       fahrenheit: Bool, degree: String, windInMph: Bool, windLabel: String, hours: Int?) async throws -> String {
        var components = URLComponents(string: "https://api.met.no/weatherapi/locationforecast/2.0/compact")!
        // At most four decimals, as MET Norway asks (more only defeats its cache).
        components.queryItems = [
            URLQueryItem(name: "lat", value: String(format: "%.4f", latitude)),
            URLQueryItem(name: "lon", value: String(format: "%.4f", longitude)),
        ]
        var request = URLRequest(url: components.url!)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let data = try await WeatherFetch.data(for: request, started: Date(), budget: budget)
        return try report(from: data, placeLabel: placeLabel, timeZone: timeZone, fahrenheit: fahrenheit, degree: degree,
                          windInMph: windInMph, windLabel: windLabel, hours: hours)
    }

    /// The report from MET Norway's compact JSON. `now` for tests.
    static func report(from data: Data, placeLabel: String, timeZone: TimeZone, fahrenheit: Bool, degree: String,
                       windInMph: Bool, windLabel: String, hours: Int?, now: Date = Date()) throws -> String {
        let series = try JSONDecoder().decode(Response.self, from: data).properties.timeseries
        let parse = ISO8601DateFormatter()
        let entries: [(date: Date, data: Response.EntryData)] = series.compactMap { entry in
            parse.date(from: entry.time).map { ($0, entry.data) }
        }
        // The entry for this hour (the first that hasn't ended), else the first.
        guard let current = entries.first(where: { $0.date.addingTimeInterval(3600) > now }) ?? entries.first else {
            throw METError.empty
        }
        func temperature(_ celsius: Double) -> Int { Int((fahrenheit ? celsius * 9 / 5 + 32 : celsius).rounded()) }
        func symbol(_ data: Response.EntryData) -> String? {
            (data.next_1_hours ?? data.next_6_hours ?? data.next_12_hours)?.summary?.symbol_code
        }
        let details = current.data.instant.details
        var parts = [symbol(current.data).map(condition) ?? "Unknown conditions"]
        if let celsius = details.air_temperature { parts.append("\(temperature(celsius))\(degree)") }
        if let humidity = details.relative_humidity { parts.append("\(Int(humidity.rounded()))% humidity") }
        if let speed = details.wind_speed { parts.append("wind \(Int((speed * (windInMph ? 2.23694 : 3.6)).rounded())) \(windLabel)") }
        var result = "Weather in \(placeLabel): " + parts.joined(separator: ", ") + "."

        // Days in the place's own time: the high and low of the hours given, and the conditions nearest midday.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let today = calendar.startOfDay(for: now)
        let byDay = Dictionary(grouping: entries.filter { $0.date >= today }) { calendar.startOfDay(for: $0.date) }
        let dayLabel = DateFormatter()
        dayLabel.locale = Locale(identifier: "en_US_POSIX")
        dayLabel.timeZone = timeZone
        dayLabel.dateFormat = "EEE"
        let lines = byDay.keys.sorted().prefix(7).compactMap { day -> String? in
            let hours = byDay[day] ?? []
            let temperatures = hours.compactMap { $0.data.instant.details.air_temperature }
            guard let high = temperatures.max(), let low = temperatures.min() else { return nil }
            let midday = hours.min { abs(calendar.component(.hour, from: $0.date) - 12) < abs(calendar.component(.hour, from: $1.date) - 12) }
            let words = midday.flatMap { symbol($0.data) }.map(condition) ?? "Unknown conditions"
            return "\(dayLabel.string(from: day)): \(words), high \(temperature(high))\(degree), low \(temperature(low))\(degree)"
        }
        if !lines.isEmpty { result += "\n\n7-day forecast:\n" + lines.joined(separator: "\n") }

        if let hours {
            let label = DateFormatter()
            label.locale = Locale(identifier: "en_US_POSIX")
            label.timeZone = timeZone
            label.dateFormat = "EEE HH:mm"
            let hourly = entries.filter { $0.date.addingTimeInterval(3600) > now && $0.data.next_1_hours != nil }
                .prefix(min(max(hours, 1), 48))
                .map { entry -> String in
                    let celsius = entry.data.instant.details.air_temperature.map { "\(temperature($0))\(degree)" } ?? "?"
                    let rain = entry.data.next_1_hours?.details?.precipitation_amount
                        .flatMap { $0 > 0 ? String(format: ", rain %.1f mm", $0) : nil } ?? ""
                    return "\(label.string(from: entry.date)): \(celsius)\(rain), \(symbol(entry.data).map(condition) ?? "Unknown conditions")"
                }
            result += "\n\nNext \(hourly.count) hours (local time there):\n" + hourly.joined(separator: "\n")
        }
        return result + "\n\n(Forecast from MET Norway: Open-Meteo didn't answer.)"
    }

    enum METError: Error, LocalizedError {
        case empty
        var errorDescription: String? { "the backup weather service had no forecast for that place" }
    }

    /// Words for a MET Norway symbol code ("lightrainshowers_day" → "Light rain showers"), in the style of the
    /// Open-Meteo report's.
    static func condition(_ code: String) -> String {
        let base = code.split(separator: "_").first.map(String.init) ?? code
        let named: [String: String] = [
            "clearsky": "Clear sky", "fair": "Mainly clear", "partlycloudy": "Partly cloudy", "cloudy": "Overcast",
            "fog": "Fog",
        ]
        if let words = named[base] { return words }
        var words = base
        let intensity = words.hasPrefix("light") ? "Light " : words.hasPrefix("heavy") ? "Heavy " : ""
        for prefix in ["light", "heavy"] where words.hasPrefix(prefix) { words.removeFirst(prefix.count) }
        let thunder = words.hasSuffix("andthunder")
        if thunder { words.removeLast("andthunder".count) }
        let kind: String
        switch words {
        case "rain": kind = "rain"
        case "rainshowers": kind = "rain showers"
        case "snow": kind = "snow"
        case "snowshowers": kind = "snow showers"
        case "sleet": kind = "sleet"
        case "sleetshowers": kind = "sleet showers"
        default: return thunder ? "Thunderstorm" : base
        }
        let phrase = intensity.isEmpty ? kind.prefix(1).uppercased() + kind.dropFirst() : intensity + kind
        return thunder ? phrase + " and thunder" : phrase
    }
}
