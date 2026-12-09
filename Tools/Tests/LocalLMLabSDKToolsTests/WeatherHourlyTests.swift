import Foundation
import FoundationModels
import Testing
import LocalLMLabSDKCore
@testable import LocalLMLabSDKTools

// Weather's hourly group.

private func picked(_ text: String) -> Bool { WeatherGroups.all().contains { $0.isPicked(by: text) } }

@Test func aTimeOfDayPicksTheHourlyGroup() {
    for request in ["Will it rain this afternoon?", "What's the temperature at 6pm in Boston?", "Hourly forecast for Paris",
                    "Is it going to snow tonight?", "When will the rain stop?", "Any rain in the next 3 hours?"] {
        #expect(picked(request), "\(request)")
    }
    for request in ["What's the weather in Paris?", "Will it rain this weekend?", "How hot will it be on Friday?"] {
        #expect(!picked(request), "\(request)")
    }
}

@Test func theHourlyGroupAddsHoursToGetWeather() throws {
    let plugin = WeatherPlugin()
    #expect(plugin.makeTools().first is WeatherTool)
    let hourly = try #require(plugin.makeTools(groups: ["hourly"]).first as? GroupedTool)
    #expect(hourly.name == "getWeather")
    let data = try JSONEncoder().encode(hourly.parameters)
    let properties = (try JSONSerialization.jsonObject(with: data) as? [String: Any])?["properties"] as? [String: Any]
    #expect(Set(properties?.keys.map { $0 } ?? []) == ["location", "hours"])
    #expect(hourly.description.hasPrefix(WeatherTool.defaultDescription))
    #expect(hourly.impact == .read)
}

@Test func hoursStartAtTheCurrentOneInThePlacesTime() {
    // Tokyo, UTC+9; now is 14:20 there (05:20 UTC on Nov 7).
    let hourly = WeatherTool.ForecastResponse.Hourly(
        time: ["2026-11-07T13:00", "2026-11-07T14:00", "2026-11-07T15:00", "2026-11-07T16:00"],
        temperature_2m: [17.4, 18.2, 18.6, 17.0], precipitation_probability: [10, 20, 40, nil], weather_code: [2, 3, 80, 61])
    let now = ISO8601DateFormatter().date(from: "2026-11-07T05:20:00Z")!
    let text = WeatherTool.hourlyLines(hourly, hours: 2, degree: "°C", utcOffset: 9 * 3600, now: now)
    #expect(text == "Next 2 hours (local time there):\nSat 14:00: 18°C, rain 20%, Overcast\nSat 15:00: 19°C, rain 40%, Rain showers")
}
