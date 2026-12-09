import AppKit
import CoreLocation
import Foundation
import LocalLMLabSDKCore
import MapKit
import os

// Fourth permission-gated connector. One-shot only — no continuous
// tracking, no background updates: a question needs where the Mac is now,
// and nothing more is collected. Same TCC-grant-tied-to-bundle-identity shape as
// Calendar/Reminders/Contacts, but CoreLocation's consent flow is tied to an
// actual location request rather than a standalone "may I" call — see
// requestAccess() below for why that matters.
@available(macOS 26.0, *)
final class LocationAccess: NSObject, CLLocationManagerDelegate, @unchecked Sendable {
    public static let shared = LocationAccess()

    private let manager = CLLocationManager()
    // Guarded by only ever being touched on the main thread — set from
    // fetchOneLocationFix() (hopped to @MainActor) and resumed from the
    // CLLocationManagerDelegate callbacks below, which CoreLocation delivers
    // on the thread the manager's delegate was set from (main, here). Carries
    // the raw CLLocation, not the final LocationSummary — reverse geocoding
    // (currentLocation()) happens as a separate step after the fix arrives,
    // so a slow/failed geocode can't cost us coordinates we already have.
    private var locationContinuation: CheckedContinuation<CLLocation?, Never>?
    // When the fetch in flight gives up (its 15-second timeout): a "location unknown" error before then asks again.
    // Main thread only, like locationContinuation.
    private var fetchDeadline: ContinuousClock.Instant?

    // Why the most recent currentLocation() call returned nil, if it did — nil itself when the
    // last attempt succeeded or none has run yet. Read by LocalToolServer (LocalLM Lab) to fold
    // into the "location.current" tool's own error text, since that text is what actually reaches
    // the persisted dev log (server/devlog.go's per-run tool-call trace) — Location has turned out
    // to fail in enough different, hard-to-reproduce ways in the field (denied, restricted, no
    // fix, no delegate callback at all) that a single generic "could not determine location"
    // string isn't enough for either the user or us to tell which one happened after the fact.
    // Same nonisolated-unsafe pattern as authorizationStatus/isAuthorized below — read from
    // whatever thread LocalToolServer's guard runs on, same as those.
    public private(set) var lastFetchFailureReason: String?

    override private init() {
        super.init()
        manager.delegate = self
    }

    public var authorizationStatus: CLAuthorizationStatus {
        manager.authorizationStatus
    }

    // macOS apps get `.authorizedAlways` (there's no separate "when in use"
    // tier the way iOS distinguishes them) once granted; `.authorized` is
    // the older, now-deprecated case some systems may still report.
    public var isAuthorized: Bool {
        authorizationStatus == .authorizedAlways || authorizationStatus == .authorized
    }


    // The only usage-description key macOS reads for Location is NSLocationUsageDescription —
    // Apple's Information Property List reference lists NSLocationWhenInUseUsageDescription and
    // NSLocationAlwaysAndWhenInUseUsageDescription as iOS/iPadOS/visionOS-only, and each says
    // "If you need location information in a macOS app, use NSLocationUsageDescription instead."
    // Found the hard way: LocalLM Chat and ChatAgain shipped only the WhenInUse key, so Allow on a
    // Location card failed here every time. That case gets its own message, since "Run the
    // packaged .app" is the wrong advice for a packaged app with the iOS key. Takes the info
    // dictionary (rather than reading Bundle.main) so tests can check it.
    static func missingUsageDescriptionError(infoDictionary: [String: Any]?) -> String? {
        if infoDictionary?["NSLocationUsageDescription"] != nil { return nil }
        if infoDictionary?["NSLocationWhenInUseUsageDescription"] != nil
            || infoDictionary?["NSLocationAlwaysAndWhenInUseUsageDescription"] != nil {
            return "This app's Info.plist has only the iOS Location key (NSLocationWhenInUseUsageDescription), which macOS ignores, so macOS won't show the permission dialog. Add NSLocationUsageDescription to the app's Info.plist."
        }
        return "This build has no Location usage description in its Info.plist, so macOS won't show the permission dialog at all. Run the packaged .app (scripts/build-dev-app.sh for a quick dev build, or scripts/release-macos.sh for a signed release build) instead of the raw binary."
    }


    // No-op: authorization changes are picked up by re-reading
    // authorizationStatus directly (requestAccess() polls it after its
    // trigger-fetch attempt settles; LocalAISettingsView re-reads it via
    // refreshLocationAuthStatus() on window focus). Kept as an explicit
    // empty implementation, not omitted, as a marker that this was
    // deliberately simplified away from an earlier continuation-based
    // design that depended on this callback firing — see requestAccess()'s
    // comment for why that assumption didn't hold on modern macOS.
    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {}


    public struct LocationSummary: Codable {
        public var latitude: Double
        public var longitude: Double
        public var horizontalAccuracyMeters: Double
        public var timestamp: String
        // Best-effort reverse-geocoded place name (e.g. "Fremont, CA") —
        // nil if reverse geocoding failed or timed out. Added because the
        // model, given only raw coordinates, would otherwise guess a place
        // name from its own general knowledge rather than resolve one
        // properly — confirmed in testing: it guessed "San Francisco" for
        // coordinates that are actually ~40mi away, near Fremont/Milpitas.
        public var placeName: String?
    }

    // One-shot only — requestLocation()
    // (see fetchOneLocationUpdate() below) is CoreLocation's own one-shot
    // primitive, not a subscription. No internal isAuthorized gate:
    // requestAccess() deliberately calls this
    // *before* authorization exists, since attempting a real fetch is what
    // triggers the system consent dialog on modern macOS. The
    // "location.current" tool-call path (LocalToolServer) already checks
    // isAuthorized itself before ever reaching this function.
    //
    // Races the actual fetch against a 15-second timeout — found the hard
    // way that this was missing entirely: with no timeout here, a tool call
    // that couldn't get a fix (e.g. Location Services enabled but the Mac
    // can't resolve one right now) hung the underlying IPC connection, the
    // LocalToolServer thread handling it, and the whole LLM tool call
    // indefinitely, with nothing surfacing to the user beyond "it's still
    // thinking." The 30-second race in requestAccess() only covered the
    // grant flow, not this — every caller of currentLocation() needs its
    // own bound, not just the one at the top of the request/grant path.
    public func currentLocation() async -> LocationSummary? {
        // Cleared up front, not just on success below — a stale reason from a previous failed
        // attempt must never survive into a call that's still in flight, since a caller reading
        // lastFetchFailureReason mid-fetch (unlikely but not impossible given this is read
        // cross-thread) should see "no known reason yet," not last time's.
        lastFetchFailureReason = nil
        guard let fix = await fetchOneLocationFix() else { return nil }

        let placeName = await reverseGeocode(fix)
        let formatter = ISO8601DateFormatter()
        return LocationSummary(
            latitude: fix.coordinate.latitude,
            longitude: fix.coordinate.longitude,
            horizontalAccuracyMeters: fix.horizontalAccuracy,
            timestamp: formatter.string(from: fix.timestamp),
            placeName: placeName
        )
    }

    // Best-effort, separately bounded from the fix itself — reverse
    // geocoding is its own network/system-dependent call, and after the
    // location-hang lessons above, a second unbounded external call here
    // would be exactly the same mistake again. A failure or timeout here
    // still returns the coordinates from currentLocation(), just without a
    // place name, rather than losing the whole result.
    private func reverseGeocode(_ location: CLLocation) async -> String? {
        await withTaskGroup(of: String?.self) { group in
            group.addTask {
                guard let request = MKReverseGeocodingRequest(location: location) else { return nil }
                guard let mapItems = try? await request.mapItems, let first = mapItems.first else { return nil }
                return first.address?.shortAddress ?? first.address?.fullAddress
            }
            group.addTask {
                try? await Task.sleep(for: .seconds(8))
                return nil
            }
            let result = await group.next() ?? nil
            group.cancelAll()
            return result
        }
    }

    // Deliberately the classic delegate-based CLLocationManager.requestLocation()
    // API, not the newer CLLocationUpdate.liveUpdates(_:) async stream this
    // originally used. Found via CoreLocation's headers
    // (CLLocationUpdater.h's CLUpdate class) that liveUpdates' underlying
    // CLUpdate carries an `insufficientlyInUse` diagnostic flag — "True if
    // updates will be suspended while the app is not sufficiently in-use."
    //
    // Switching to requestLocation() alone turned out NOT to be enough,
    // though — confirmed by sampling the chooser process mid-hang against a
    // real granted permission: `sample <pid>` showed the main thread parked
    // in its normal idle event loop and *no thread anywhere* executing any
    // CoreLocation/LocationAccess code, meaning CLLocationManager never
    // invoked either delegate callback at all. The `insufficientlyInUse`
    // gating isn't specific to the newer liveUpdates surface — it (or
    // something equivalent) applies to CLLocationManager as a whole on this
    // macOS version, tied to this chooser process's `.accessory` activation
    // policy (no Dock icon, a background
    // process). Apple's documented
    // fix for "background app needs location" is CLServiceSession, but its
    // header marks it API_UNAVAILABLE(macos) — doesn't exist on this
    // platform. The only working fix found: briefly become a `.regular`,
    // activated app for the duration of the fetch (see
    // enterForegroundForLocationRequest()/exitForegroundForLocationRequest()
    // below) — a deliberate, user-approved trade-off against this app's
    // otherwise-careful no-Dock-icon design, scoped as tightly as possible
    // (only while a fetch is actually in flight).
    @MainActor
    private func fetchOneLocationFix() async -> CLLocation? {
        enterForegroundForLocationRequest()
        return await withCheckedContinuation { continuation in
            locationContinuation = continuation
            fetchDeadline = ContinuousClock.now + .seconds(15)
            manager.requestLocation()
            // Guarantees the continuation resumes within 15s even if CLLocationManager's
            // delegate never fires at all — confirmed happening in practice via a live process
            // sample (main thread idle in its normal event loop, zero CoreLocation frames
            // anywhere). Racing this against the continuation via withTaskGroup (an earlier
            // version of this method) was NOT sufficient: cancelling the losing side of a
            // TaskGroup race doesn't force a checked continuation to resume, so it just leaked
            // forever instead of timing out. This timer resumes the SAME continuation directly,
            // which is the only way to actually guarantee it completes.
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(15))
                // No await here — this Task inherits @MainActor isolation from
                // fetchOneLocationFix() (its enclosing, @MainActor context), and
                // timeoutIfStillWaitingOnLocationContinuation() is itself @MainActor, so this is
                // already a same-actor call, not a real suspension.
                self?.timeoutIfStillWaitingOnLocationContinuation()
            }
        }
    }

    // Only logs/records a timeout reason when the timeout is actually the one deciding the
    // outcome, not on every timeout tick regardless of whether the real delegate callback already
    // won the race — resumeLocationContinuationIfStillPending's own nil-check already handles the
    // actual resume-once guarantee; this just keeps the reason honest about which path fired.
    @MainActor
    private func timeoutIfStillWaitingOnLocationContinuation() {
        guard locationContinuation != nil else { return }
        let reason = "Timed out after 15s — CLLocationManager never called back at all (no didUpdateLocations, no didFailWithError)."
        Self.logger.error("\(reason, privacy: .public)")
        lastFetchFailureReason = reason
        resumeLocationContinuationIfStillPending(with: nil)
    }

    // Single place either the delegate callbacks or the timeout above resumes
    // locationContinuation — guarded by nil-ing it out first, so whichever of the two fires
    // second becomes a harmless no-op instead of a double-resume crash.
    @MainActor
    private func resumeLocationContinuationIfStillPending(with location: CLLocation?) {
        guard let continuation = locationContinuation else { return }
        locationContinuation = nil
        fetchDeadline = nil
        exitForegroundForLocationRequest()
        continuation.resume(returning: location)
    }

    // Restored to whatever the host app's policy actually was before the request, not hardcoded
    // to .accessory — this class is shared SDK code, not LocalLM Lab's own Chooser (which is
    // .accessory by design; see ChooserInfo.plist's LSUIElement). A normal, .regular host app
    // (e.g. a reference/example app with a Dock icon) that copies this behavior verbatim would
    // otherwise get silently demoted to .accessory the moment a location fetch completes — found
    // the hard way: this looked like an indefinite hang in a host app, because the location
    // permission dialog (or the app itself) stopped behaving normally once activation policy
    // flipped away from .regular mid-request.
    private var priorActivationPolicy: NSApplication.ActivationPolicy?

    // NSApplication activation-policy calls must happen on the main thread;
    // both call sites here (fetchOneLocationUpdate, already @MainActor) and
    // the delegate callbacks below (hopped explicitly) satisfy that.
    //
    // activate(ignoringOtherApps:) runs UNCONDITIONALLY, even when already .regular — found the
    // hard way that skipping it entirely for an already-.regular host app (this fix's first
    // attempt) reintroduced the exact hang this whole dance exists to prevent: a live debug trace
    // showed the location fetch/timeout race never settling at all, meaning CLLocationManager
    // never delivered a delegate callback. Becoming *frontmost*, not just .regular, is what
    // actually satisfies the "sufficiently in use" gating described below — the policy value
    // alone isn't sufficient. Only the *policy* change (and its restore) stays conditional, since
    // that's the part that's genuinely wrong to force on a host app that was never .accessory.
    @MainActor
    private func enterForegroundForLocationRequest() {
        let current = NSApp.activationPolicy()
        if current != .regular {
            priorActivationPolicy = current
            NSApp.setActivationPolicy(.regular)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    @MainActor
    private func exitForegroundForLocationRequest() {
        guard let prior = priorActivationPolicy else { return } // never changed it; nothing to restore
        NSApp.setActivationPolicy(prior)
        priorActivationPolicy = nil
    }

    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in resumeLocationContinuationIfStillPending(with: location) }
    }

    // Previously discarded `error` entirely — every fetch failure (denied,
    // kCLErrorLocationUnknown, network, etc.) surfaced identically as "could
    // not determine location" all the way up to the model, with no way to
    // tell which one actually happened. Now captured two ways: os_log (for
    // `log stream`/Console.app while actively debugging) and
    // lastFetchFailureReason (for the persisted dev log real users' runs
    // already write to — see that property's doc comment).
    public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let nsError = error as NSError
        let reason = "CLLocationManager reported \(nsError.domain) \(nsError.code): \(nsError.localizedDescription)"
        Self.logger.error("\(reason, privacy: .public)")
        Task { @MainActor in
            lastFetchFailureReason = reason
            // "Location unknown" means no fix yet, not a refusal: right after access is granted macOS reports it before
            // it has placed the Mac (ChatAgain, 2026-11-25). Asks again while the fetch's 15 seconds last.
            if nsError.domain == kCLErrorDomain, nsError.code == CLError.Code.locationUnknown.rawValue,
               locationContinuation != nil, let deadline = fetchDeadline, ContinuousClock.now + .seconds(1) < deadline {
                try? await Task.sleep(for: .seconds(1))
                if locationContinuation != nil { self.manager.requestLocation() }
                return
            }
            resumeLocationContinuationIfStillPending(with: nil)
        }
    }

    private static let logger = Logger(subsystem: "ai.thisbrain.locallmlab.sdkcore", category: "LocationAccess")
}
