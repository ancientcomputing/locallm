import Foundation
import LocalLMLabSDKCore
import FoundationModels

// Ready-to-use FoundationModels Tool wrapping LocationAccess. See
// CalendarTools.swift's file-level comment for the "Path A vs Path B"
// framing — everything there applies here too. One-shot only, per
// LocationAccess.currentLocation()'s own contract — not continuous
// tracking.
@available(macOS 26.0, *)
struct GetCurrentLocationTool: Tool {
    public static let defaultDescription = "Returns the user's current location (where the user is now) — a reverse-geocoded place name (when available), latitude, longitude, horizontal accuracy in meters, and when it was fixed. Not continuous tracking; each call takes a fresh, single location reading. Requires Location access to have been granted first."

    public let name = "getCurrentLocation"
    public let description: String

    public init(description: String? = nil) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.description = (trimmed?.isEmpty == false) ? trimmed! : Self.defaultDescription
    }

    @Generable
    public struct Arguments {
        public init() {}
    }

    public func call(arguments: Arguments) async throws -> String {
        guard let location = await LocationAccess.shared.currentLocation() else {
            return "Error: \(LocationAccess.shared.lastFetchFailureReason ?? "could not determine the current location.")"
        }
        let placePrefix = location.placeName.map { "\($0) — " } ?? ""
        return "\(placePrefix)latitude \(location.latitude), longitude \(location.longitude) (±\(Int(location.horizontalAccuracyMeters))m), fixed at \(location.timestamp)."
    }
}
