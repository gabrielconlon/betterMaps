import Foundation

/// One segment of the directions sheet's mode picker. Unlike a segmented
/// control, any combination can be on at once, and together they say what
/// a journey may be made of:
/// - Walk: offer walking the whole way.
/// - Transit: ride the networks ticked under Options (bus, Luas, DART, rail).
/// - Cycle: offer cycling the whole way and, with Transit on, cycling to
///   the first stop as well (the multimodal option).
///
/// Walking to and from stops is part of every transit journey whatever the
/// Walk segment says: it only governs the walk-the-whole-way option.
enum TravelSegment: String, CaseIterable, Identifiable, Sendable {
    case walk, transit, cycle

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .walk: return "Walk"
        case .transit: return "Transit"
        case .cycle: return "Cycle"
        }
    }

    var systemImage: String {
        switch self {
        case .walk: return "figure.walk"
        case .transit: return "tram.fill"
        case .cycle: return "bicycle"
        }
    }

    /// The networks Transit switches back on when nothing was remembered.
    static let allNetworks: Set<TransitMode> = [.bus, .luas, .dart, .rail]

    /// Which segments are on for these preferences. Transit and Cycle are
    /// read from the synced preferences; Walk is a device setting
    /// (`walkDirect`) so the picker needed no new synced field.
    static func selected(prefs: DirectionsPreferencesSnapshot, walkDirect: Bool) -> Set<TravelSegment> {
        var result: Set<TravelSegment> = []
        if walkDirect { result.insert(.walk) }
        if !prefs.allowedTransitModes.isEmpty { result.insert(.transit) }
        if prefs.allowBikeDirect { result.insert(.cycle) }
        return result
    }

    /// What tapping `segment` changes. Nil when it would switch off the
    /// last segment that is on: a journey has to be made of something.
    /// Turning Transit off parks the ticked networks in `parkedNetworks`;
    /// turning it on brings them back, or every network when none were parked.
    struct Toggled: Equatable, Sendable {
        var prefs: DirectionsPreferencesSnapshot
        var walkDirect: Bool
        var parkedNetworks: Set<TransitMode>
    }

    static func toggling(_ segment: TravelSegment, prefs: DirectionsPreferencesSnapshot, walkDirect: Bool,
                         parkedNetworks: Set<TransitMode>) -> Toggled? {
        let on = selected(prefs: prefs, walkDirect: walkDirect)
        if on == [segment] { return nil }
        var result = Toggled(prefs: prefs, walkDirect: walkDirect, parkedNetworks: parkedNetworks)
        switch segment {
        case .walk:
            result.walkDirect.toggle()
        case .transit:
            if on.contains(.transit) {
                result.parkedNetworks = prefs.allowedTransitModes
                result.prefs = prefs.replacing(enabledModes: prefs.enabledModes.subtracting(allNetworks))
            } else {
                let restored = parkedNetworks.isEmpty ? allNetworks : parkedNetworks
                result.prefs = prefs.replacing(enabledModes: prefs.enabledModes.union(restored))
                result.parkedNetworks = []
            }
        case .cycle:
            result.prefs = prefs.replacing(allowBikeDirect: !prefs.allowBikeDirect)
        }
        return result
    }
}
