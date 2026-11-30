import Foundation

/// Whether a transit journey may include a cycle, and what happens to the
/// bike once the rider boards. The whole-way cycle (`allowBikeDirect`) is a
/// separate choice: this one mixes the bike into bus, Luas and train trips.
enum CycleWithTransit: String, Codable, Sendable, CaseIterable, Identifiable {
    /// Walk to and from stops, as before.
    case off
    /// Cycle to the first stop and leave the bike there; walk at the far end.
    /// The bike is not carried, so every service qualifies.
    case parkAtStop
    /// Take the bike on board and cycle at either end, on DART and trains
    /// only. Not `requireBikeTransport`: no Irish feed in Transitous says
    /// which services carry bikes, so that flag found no journey at all
    /// (Drumcondra to Kildare, 2026-11-29). Irish Rail and DART take bikes
    /// outside peak times; buses and the Luas do not.
    case bringOnBoard

    /// The networks a bike can come on.
    static let bikeCarryingModes: Set<TransitMode> = [.dart, .rail]

    var id: String { rawValue }

    var isOn: Bool { self != .off }

    /// Segment titles for the picker shown once cycling with transit is on.
    var displayName: String {
        switch self {
        case .off: return "Off"
        case .parkAtStop: return "Leave it at the stop"
        case .bringOnBoard: return "Bring it on board"
        }
    }

    /// The one-line explanation under the picker: the in-app help for it.
    var help: String {
        switch self {
        case .off:
            return "Cycle to a stop or station when that beats walking, then ride the bus, Luas or train."
        case .parkAtStop:
            return "Cycle to the first stop and lock the bike there; any service works, and you walk at the other end."
        case .bringOnBoard:
            return "Cycle at both ends and take the bike on the DART or train. Bikes aren't allowed at peak times on most trains."
        }
    }

    /// Token kept in `DirectionsPreferences.enabledModesRaw` beside the
    /// networks. That field is a synced string list that skips values it
    /// does not know (`TransitMode.init(rawValue:)` fails on these), so the
    /// choice syncs without a new CloudKit field and the Production schema
    /// deploy one would need; an older build reading the row just ignores it.
    var storageToken: String? {
        switch self {
        case .off: return nil
        case .parkAtStop: return "cycleWithTransit.park"
        case .bringOnBoard: return "cycleWithTransit.onBoard"
        }
    }

    /// Reads the choice back from the stored list; on board wins if both
    /// somehow ended up there (two devices merged).
    static func from(storedModes raw: [String]) -> CycleWithTransit {
        if raw.contains(CycleWithTransit.bringOnBoard.storageToken!) { return .bringOnBoard }
        if raw.contains(CycleWithTransit.parkAtStop.storageToken!) { return .parkAtStop }
        return .off
    }
}
