import Foundation
import LocalLMLabSDKCore
import FoundationModels

// Same shape as ClockTool — no permission, no entitlement, ready to drop into a
// LanguageModelSession's tools array directly. Sends the location to Open-Meteo, a keyless
// third-party weather API, over plain HTTPS (two GETs: geocode, then forecast) — the one network
// call among the ready-to-use tools in Core, unlike Clock which is fully local. Mirrors LocalLM
// Lab's own WeatherTool.
@available(macOS 26.0, *)
struct WeatherTool: Tool {
    public static let defaultDescription = "Looks up the current weather and 7-day forecast for a named location (city, address, or place name). Sends the location to Open-Meteo, a third-party weather service, over the network (and, if its forecast doesn't answer, the place's coordinates to MET Norway's)."

    public let name = "getWeather"
    public let description: String

    public init(description: String? = nil) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.description = (trimmed?.isEmpty == false) ? trimmed! : Self.defaultDescription
    }

    @Generable
    public struct Arguments {
        @Guide(description: "The place to get weather for, e.g. \"San Francisco\" or \"Paris, France\".")
        public var location: String

        public init(location: String) {
            self.location = location
        }
    }

    private struct GeocodeResponse: Decodable {
        struct Result: Decodable {
            var name: String
            var latitude: Double
            var longitude: Double
            var country: String?
            var admin1: String?
            /// The place's time zone ("Asia/Tokyo"): the backup forecast's days are counted in it.
            var timezone: String?
        }
        var results: [Result]?
    }

    struct ForecastResponse: Decodable {
        struct Current: Decodable {
            var temperature_2m: Double
            var apparent_temperature: Double
            var relative_humidity_2m: Double
            var wind_speed_10m: Double
            var weather_code: Int
        }
        struct Daily: Decodable {
            var time: [String]
            var weather_code: [Int]
            var temperature_2m_max: [Double]
            var temperature_2m_min: [Double]
        }
        /// With the hourly group: each hour's temperature, chance of rain and conditions, in the
        /// place's own time (`timezone=auto`).
        struct Hourly: Decodable {
            var time: [String]
            var temperature_2m: [Double]
            var precipitation_probability: [Double?]
            var weather_code: [Int]
        }
        var current: Current
        var daily: Daily?
        var hourly: Hourly?
        var utc_offset_seconds: Int?
    }

    public func call(arguments: Arguments) async throws -> String {
        await Self.report(location: arguments.location, hours: nil)
    }

    /// The weather for `location`: current conditions and seven days, and with `hours` the next N hours (1–48).
    static func report(location rawLocation: String, hours: Int?) async -> String {
        let location = rawLocation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !location.isEmpty else {
            return "Error: no location was given."
        }
        let started = Date()

        var geocodeComponents = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        geocodeComponents.queryItems = [
            URLQueryItem(name: "name", value: location),
            URLQueryItem(name: "count", value: "1"),
        ]

        let geocoded: GeocodeResponse
        do {
            let data = try await WeatherFetch.data(from: geocodeComponents.url!, started: started)
            geocoded = try JSONDecoder().decode(GeocodeResponse.self, from: data)
        } catch {
            return "Error: could not look up \"\(location)\": \(error.localizedDescription)"
        }
        guard let place = geocoded.results?.first else {
            return "Error: no location found matching \"\(location)\"."
        }

        let units = Self.units(for: .current)
        var forecastComponents = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        forecastComponents.queryItems = [
            URLQueryItem(name: "latitude", value: String(place.latitude)),
            URLQueryItem(name: "longitude", value: String(place.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min"),
            URLQueryItem(name: "forecast_days", value: "7"),
            URLQueryItem(name: "temperature_unit", value: units.temperature),
            URLQueryItem(name: "wind_speed_unit", value: units.wind),
        ]
        if hours != nil {
            forecastComponents.queryItems! += [
                URLQueryItem(name: "hourly", value: "temperature_2m,precipitation_probability,weather_code"),
                URLQueryItem(name: "timezone", value: "auto"),
            ]
        }

        let forecast: ForecastResponse
        do {
            let data = try await WeatherFetch.data(from: forecastComponents.url!, started: started)
            forecast = try JSONDecoder().decode(ForecastResponse.self, from: data)
        } catch {
            // Open-Meteo's forecast server didn't answer (or answered nonsense): MET Norway's, for the same place.
            let label = [place.name, place.admin1, place.country].compactMap { $0 }.joined(separator: ", ")
            do {
                return try await METNorwayForecast.report(
                    latitude: place.latitude, longitude: place.longitude, placeLabel: label,
                    timeZone: place.timezone.flatMap(TimeZone.init(identifier:)) ?? .current,
                    fahrenheit: units.temperature == "fahrenheit", degree: units.degree,
                    windInMph: units.wind == "mph", windLabel: units.windLabel, hours: hours)
            } catch let backup {
                return "Error: could not fetch weather for \"\(location)\": \(error.localizedDescription) "
                    + "(the backup weather service didn't answer either: \(backup.localizedDescription))"
            }
        }

        let placeLabel = [place.name, place.admin1, place.country].compactMap { $0 }.joined(separator: ", ")
        let condition = Self.weatherCodeDescription(forecast.current.weather_code)
        let temperature = Int(forecast.current.temperature_2m.rounded())
        let feelsLike = Int(forecast.current.apparent_temperature.rounded())
        let humidity = Int(forecast.current.relative_humidity_2m.rounded())
        let wind = Int(forecast.current.wind_speed_10m.rounded())
        var result = "Weather in \(placeLabel): \(condition), \(temperature)\(units.degree) (feels like \(feelsLike)\(units.degree)), \(humidity)% humidity, wind \(wind) \(units.windLabel)."

        if let daily = forecast.daily {
            let dayFormatter = DateFormatter()
            dayFormatter.dateFormat = "yyyy-MM-dd"
            let labelFormatter = DateFormatter()
            labelFormatter.dateFormat = "EEE"

            let lines = daily.time.indices.map { i -> String in
                let dayLabel = dayFormatter.date(from: daily.time[i]).map { labelFormatter.string(from: $0) } ?? daily.time[i]
                let dayCondition = Self.weatherCodeDescription(daily.weather_code[i])
                let high = Int(daily.temperature_2m_max[i].rounded())
                let low = Int(daily.temperature_2m_min[i].rounded())
                return "\(dayLabel): \(dayCondition), high \(high)\(units.degree), low \(low)\(units.degree)"
            }
            result += "\n\n7-day forecast:\n" + lines.joined(separator: "\n")
        }
        if let hours, let hourly = forecast.hourly {
            result += "\n\n" + hourlyLines(hourly, hours: hours, degree: units.degree, utcOffset: forecast.utc_offset_seconds ?? 0)
        }

        return result
    }

    /// "Next 6 hours (local time there):" and a line per hour from the current one: "Sat 15:00: 18°C, rain 40%,
    /// Rain showers". Open-Meteo gives the hours from midnight in the place's time (`utcOffset` from UTC); those gone
    /// are left out.
    static func hourlyLines(_ hourly: ForecastResponse.Hourly, hours: Int, degree: String, utcOffset: Int, now: Date = Date()) -> String {
        let parse = DateFormatter()
        parse.locale = Locale(identifier: "en_US_POSIX")
        parse.timeZone = TimeZone(secondsFromGMT: utcOffset)
        parse.dateFormat = "yyyy-MM-dd'T'HH:mm"
        let label = DateFormatter()
        label.locale = Locale(identifier: "en_US_POSIX")
        label.timeZone = parse.timeZone
        label.dateFormat = "EEE HH:mm"
        let start = hourly.time.firstIndex { parse.date(from: $0).map { $0.addingTimeInterval(3600) > now } ?? false } ?? 0
        let lines = hourly.time.indices.dropFirst(start).prefix(min(max(hours, 1), 48)).map { i -> String in
            let when = parse.date(from: hourly.time[i]).map { label.string(from: $0) } ?? hourly.time[i]
            let rain = hourly.precipitation_probability[i].map { ", rain \(Int($0.rounded()))%" } ?? ""
            return "\(when): \(Int(hourly.temperature_2m[i].rounded()))\(degree)\(rain), \(weatherCodeDescription(hourly.weather_code[i]))"
        }
        return "Next \(lines.count) hours (local time there):\n" + lines.joined(separator: "\n")
    }

    struct Units: Equatable {
        let temperature: String, degree: String, wind: String, windLabel: String
    }

    /// The Mac's region's units, as the Weather app uses: °F and mph in the US, °C and mph in the UK, °C and km/h
    /// elsewhere.
    static func units(for locale: Locale) -> Units {
        switch locale.measurementSystem {
        case .us: Units(temperature: "fahrenheit", degree: "°F", wind: "mph", windLabel: "mph")
        case .uk: Units(temperature: "celsius", degree: "°C", wind: "mph", windLabel: "mph")
        default: Units(temperature: "celsius", degree: "°C", wind: "kmh", windLabel: "km/h")
        }
    }

    // WMO weather codes, per Open-Meteo's documented mapping.
    static func weatherCodeDescription(_ code: Int) -> String {
        switch code {
        case 0: return "Clear sky"
        case 1: return "Mainly clear"
        case 2: return "Partly cloudy"
        case 3: return "Overcast"
        case 45, 48: return "Fog"
        case 51, 53, 55: return "Drizzle"
        case 56, 57: return "Freezing drizzle"
        case 61, 63, 65: return "Rain"
        case 66, 67: return "Freezing rain"
        case 71, 73, 75: return "Snow"
        case 77: return "Snow grains"
        case 80, 81, 82: return "Rain showers"
        case 85, 86: return "Snow showers"
        case 95: return "Thunderstorm"
        case 96, 99: return "Thunderstorm with hail"
        default: return "Unknown conditions"
        }
    }
}

// The hourly group. "Will it rain this afternoon?" needs hours, not the day's summary; the group adds
// `hours` to getWeather only when a message asks about a time of day.

enum WeatherGroups {
    static let hourly = "hourly"

    static func all() -> [ToolOptionGroup] {
        [ToolOptionGroup(id: hourly, tools: ["getWeather"], triggers: [
            #"(?i)\b(hourly|hour by hour|by the hour|this (morning|afternoon|evening)|tonight|overnight|later today)\b"#,
            #"(?i)\b(at|by|around|until|after|before) \d{1,2}(:\d{2})? ?(am|pm|o'clock)\b"#,
            #"(?i)\b(in|over|for) the next (\d+|few|couple of) hours?\b"#,
            #"(?i)\bwhen (does|will) (it|the rain|the snow) (stop|start|end)\b"#])]
    }
}

/// getWeather with the hourly group: the same tool, with `hours`.
struct WeatherTools: GroupedToolSet {
    func hourly() -> GroupedTool {
        let properties: [DynamicGenerationSchema.Property] = [
            string("location", "The place to get weather for, e.g. \"San Francisco\" or \"Paris, France\".", optional: false),
            int("hours", "Also list the next N hours, 1 to 48, each with temperature, chance of rain and conditions, e.g. 12 for \"this afternoon\". Omit for the day's summary only."),
        ]
        return make("getWeather", WeatherTool.defaultDescription
                    + " With hours, it also gives each of the next hours, in the place's own time.", properties, impact: .read) { args in
            await WeatherTool.report(location: args.string("location") ?? "", hours: args.int("hours"))
        }
    }
}
