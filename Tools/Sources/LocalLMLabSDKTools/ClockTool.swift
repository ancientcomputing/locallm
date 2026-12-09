import Foundation
import LocalLMLabSDKCore
import FoundationModels

// Unlike CalendarAccess/RemindersAccess/ContactsAccess/LocationAccess (see SystemPermissions.swift),
// this is not a permission-gated connector — no entitlement, no Info.plist usage-description key,
// no TCC prompt. It's a ready-to-use FoundationModels Tool a host app can drop straight into a
// LanguageModelSession's tools array. Mirrors LocalLM Lab's own ClockTool.
@available(macOS 26.0, *)
struct ClockTool: Tool {
    public static let defaultDescription = "Returns the current date and time on this Mac, or in another time zone (give timeZone for a place's local time). Not related to file timestamps."

    public let name = "getCurrentTime"
    public let description: String

    public init(description: String? = nil) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.description = (trimmed?.isEmpty == false) ? trimmed! : Self.defaultDescription
    }

    @Generable
    public struct Arguments {
        /// Converting is done here, not by the model: asked "what time is it in Tokyo?", Private
        /// Cloud Compute read this Mac's time right and then added an hour too many (DoomChat,
        /// 2026-10-21).
        @Guide(description: "For a place's local time: an IANA time zone such as Asia/Tokyo or America/New_York, or the city's name. Leave empty for this Mac's time.")
        public var timeZone: String?

        public init(timeZone: String? = nil) {
            self.timeZone = timeZone
        }
    }

    public func call(arguments: Arguments) async throws -> String {
        let now = Date()
        let here = Self.format(now, in: .current)
        guard let asked = arguments.timeZone?.trimmingCharacters(in: .whitespacesAndNewlines), !asked.isEmpty else { return here }
        guard let zone = Self.timeZone(named: asked) else {
            return "Unknown time zone \"\(asked)\": use an IANA name such as Asia/Tokyo. On this Mac it's \(here)."
        }
        return "In \(zone.identifier): \(Self.format(now, in: zone)). On this Mac: \(here)."
    }

    /// `name` as an IANA identifier ("Asia/Tokyo"), a city in one ("Tokyo", "new york", "Sao Paulo"),
    /// or an abbreviation ("JST", "UTC"), whatever the case. Nil when nothing matches.
    public static func timeZone(named name: String) -> TimeZone? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let zone = TimeZone(identifier: trimmed) { return zone }
        let key = trimmed.lowercased().replacingOccurrences(of: " ", with: "_")
        if let id = TimeZone.knownTimeZoneIdentifiers.first(where: { $0.lowercased() == key }) { return TimeZone(identifier: id) }
        let folded = key.folding(options: .diacriticInsensitive, locale: nil)
        if let id = TimeZone.knownTimeZoneIdentifiers.first(where: {
            ($0.split(separator: "/").last.map(String.init) ?? "").lowercased().folding(options: .diacriticInsensitive, locale: nil) == folded
        }) {
            return TimeZone(identifier: id)
        }
        return TimeZone(abbreviation: trimmed.uppercased())
    }

    private static func format(_ date: Date, in zone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .full
        formatter.timeStyle = .long
        formatter.timeZone = zone
        return formatter.string(from: date)
    }
}
