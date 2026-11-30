import Foundation
import SwiftData

/// How the user likes to travel: walking tolerance, which networks to ride,
/// how many changes they will put up with. One row per user, synced through
/// iCloud like every other `@Model` here.
///
/// Every stored property has a default and there is no `@Attribute(.unique)`:
/// this app's ModelContainer mirrors to CloudKit, which rejects unique
/// constraints and requires defaults (see `FavoriteTransitRoute`). Because
/// there is no unique key, each device may insert its own row before the
/// first sync; `fetchOrCreate` collapses those to the newest.
@Model
final class DirectionsPreferences {
    /// How far the user will walk to or from a stop: one of
    /// `DirectionsPreferencesSnapshot.walkToleranceSteps`, where 0 means
    /// no limit. Rows written before the longer steps existed hold 5–20,
    /// which are still steps.
    var walkToleranceMinutes: Int = 10
    /// `TransitMode.rawValue`s the planner may use. Stored as strings so a
    /// future mode does not need a migration. Also holds the
    /// `CycleWithTransit.storageToken`, which no `TransitMode` reads.
    var enabledModesRaw: [String] = ["bus", "luas", "dart", "rail"]
    /// Offer a cycle-the-whole-way option alongside transit.
    var allowBikeDirect: Bool = false
    var maxTransfers: Int = 2
    /// Put a rail/DART option first when it exists and does not add more
    /// than `preferRailWalkCeilingMinutes` of walking.
    var preferRail: Bool = true
    var preferRailWalkCeilingMinutes: Int = 20
    /// Prefer options with less walking when rain is likely.
    var rainAware: Bool = true
    /// Rain probability (percent) above which `rainAware` kicks in.
    var rainProbabilityThreshold: Int = 50
    /// `CyclingStyle.rawValue` for the cycle-the-whole-way option. A string
    /// so a future style needs no migration; unknown values read as quiet.
    var cyclingStyleRaw: String = CyclingStyle.quiet.rawValue
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init(snapshot: DirectionsPreferencesSnapshot = .default) {
        let now = Date()
        self.createdAt = now
        self.updatedAt = now
        apply(snapshot, at: now)
    }

    var snapshot: DirectionsPreferencesSnapshot {
        DirectionsPreferencesSnapshot(
            walkToleranceMinutes: walkToleranceMinutes,
            enabledModes: Set(enabledModesRaw.compactMap(TransitMode.init(rawValue:))),
            allowBikeDirect: allowBikeDirect,
            maxTransfers: maxTransfers,
            preferRail: preferRail,
            preferRailWalkCeilingMinutes: preferRailWalkCeilingMinutes,
            rainAware: rainAware,
            rainProbabilityThreshold: rainProbabilityThreshold,
            cyclingStyle: CyclingStyle(rawValue: cyclingStyleRaw) ?? .quiet,
            cycleWithTransit: CycleWithTransit.from(storedModes: enabledModesRaw)
        )
    }

    /// Copies every field from `s` and bumps `updatedAt`. Does not save.
    func apply(_ s: DirectionsPreferencesSnapshot) {
        apply(s, at: Date())
    }

    private func apply(_ s: DirectionsPreferencesSnapshot, at date: Date) {
        walkToleranceMinutes = s.walkToleranceMinutes
        enabledModesRaw = (s.enabledModes.map(\.rawValue) + [s.cycleWithTransit.storageToken].compactMap { $0 }).sorted()
        allowBikeDirect = s.allowBikeDirect
        maxTransfers = s.maxTransfers
        preferRail = s.preferRail
        preferRailWalkCeilingMinutes = s.preferRailWalkCeilingMinutes
        rainAware = s.rainAware
        rainProbabilityThreshold = s.rainProbabilityThreshold
        cyclingStyleRaw = s.cyclingStyle.rawValue
        updatedAt = date
    }

    /// The single preferences row. Keeps the newest by `updatedAt` and deletes
    /// any extras CloudKit merged in from other devices; inserts a default row
    /// when there is none. Does not save; the caller does.
    @MainActor
    static func fetchOrCreate(in context: ModelContext) throws -> DirectionsPreferences {
        let descriptor = FetchDescriptor<DirectionsPreferences>(
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        let rows = try context.fetch(descriptor)
        if let newest = rows.first {
            for extra in rows.dropFirst() { context.delete(extra) }
            return newest
        }
        let fresh = DirectionsPreferences()
        context.insert(fresh)
        return fresh
    }

    /// `fetchOrCreate` and the save that makes it stick: the one call for
    /// views that need the row to exist before they bind to it.
    @MainActor
    @discardableResult
    static func ensureRow(in context: ModelContext) throws -> DirectionsPreferences {
        let row = try fetchOrCreate(in: context)
        if context.hasChanges { try context.save() }
        return row
    }

    /// `cached` while it is still a live row of `context`, else the row
    /// `fetchOrCreate` picks now. Callers that hold a row across saves go
    /// through this before reading `snapshot` or calling `apply`, so a row
    /// CloudKit (or `fetchOrCreate` on another screen) deleted is never
    /// written to. `isDeleted` only covers a deletion not yet saved, so a
    /// saved one is caught by looking the id up in the store.
    @MainActor
    static func liveRow(_ cached: DirectionsPreferences?, in context: ModelContext) throws -> DirectionsPreferences {
        if let cached, !cached.isDeleted, try isStored(cached, in: context) { return cached }
        return try fetchOrCreate(in: context)
    }

    @MainActor
    private static func isStored(_ row: DirectionsPreferences, in context: ModelContext) throws -> Bool {
        let id = row.persistentModelID
        let descriptor = FetchDescriptor<DirectionsPreferences>(predicate: #Predicate { $0.persistentModelID == id })
        return try context.fetchCount(descriptor) == 1
    }
}

/// Value copy of `DirectionsPreferences` for passing across actors and into
/// `JourneyRequest`. The initializer clamps every field to its valid range.
struct DirectionsPreferencesSnapshot: Sendable, Hashable, Codable {
    /// The walk tolerances the UI offers, in slider order; 0 is "no limit".
    /// Other values snap to the nearest.
    static let walkToleranceSteps = [5, 10, 15, 20, 30, 45, 0]
    /// Marker value for "walk any distance".
    static let noWalkLimit = 0

    let walkToleranceMinutes: Int
    let enabledModes: Set<TransitMode>
    let allowBikeDirect: Bool
    let maxTransfers: Int
    let preferRail: Bool
    let preferRailWalkCeilingMinutes: Int
    let rainAware: Bool
    let rainProbabilityThreshold: Int
    /// How the cycle-the-whole-way route is chosen.
    let cyclingStyle: CyclingStyle
    /// Whether transit journeys may start (or end) with a cycle.
    let cycleWithTransit: CycleWithTransit

    static let `default` = DirectionsPreferencesSnapshot(
        walkToleranceMinutes: 10,
        enabledModes: [.bus, .luas, .dart, .rail],
        allowBikeDirect: false,
        maxTransfers: 2,
        preferRail: true,
        preferRailWalkCeilingMinutes: 20,
        rainAware: true,
        rainProbabilityThreshold: 50,
        cyclingStyle: .quiet,
        cycleWithTransit: .off
    )

    init(walkToleranceMinutes: Int, enabledModes: Set<TransitMode>, allowBikeDirect: Bool,
         maxTransfers: Int, preferRail: Bool, preferRailWalkCeilingMinutes: Int,
         rainAware: Bool, rainProbabilityThreshold: Int, cyclingStyle: CyclingStyle = .quiet,
         cycleWithTransit: CycleWithTransit = .off) {
        self.walkToleranceMinutes = Self.snapWalkTolerance(walkToleranceMinutes)
        self.enabledModes = enabledModes
        self.allowBikeDirect = allowBikeDirect
        self.maxTransfers = min(max(maxTransfers, 0), 4)
        self.preferRail = preferRail
        self.preferRailWalkCeilingMinutes = min(max(preferRailWalkCeilingMinutes, 0), 60)
        self.rainAware = rainAware
        self.rainProbabilityThreshold = min(max(rainProbabilityThreshold, 0), 100)
        self.cyclingStyle = cyclingStyle
        self.cycleWithTransit = cycleWithTransit
    }

    /// Nearest of 5…45; 0 and anything over 45 mean no limit. An exact
    /// midpoint (12 vs 13) rounds down to the smaller step.
    static func snapWalkTolerance(_ minutes: Int) -> Int {
        let finite = walkToleranceSteps.filter { $0 != noWalkLimit }
        guard minutes != noWalkLimit, minutes <= finite.max()! else { return noWalkLimit }
        var best = finite[0]
        for step in finite where abs(step - minutes) < abs(best - minutes) {
            best = step
        }
        return best
    }

    /// A walk limit in minutes as the planner and ranker take it: seconds,
    /// or nil when `minutes` is `noWalkLimit`. The one place that
    /// conversion lives.
    static func walkSeconds(forMinutes minutes: Int) -> Int? {
        minutes == noWalkLimit ? nil : minutes * 60
    }

    /// The walk limit in seconds; nil when there is none.
    var walkToleranceSeconds: Int? {
        Self.walkSeconds(forMinutes: walkToleranceMinutes)
    }

    /// "Walk up to 30 min" / "Walk any distance", for the slider and the
    /// sheet's Options summary.
    var walkToleranceLabel: String {
        Self.walkToleranceLabel(forMinutes: walkToleranceMinutes)
    }

    /// `walkToleranceLabel` for a value the slider is still being dragged to.
    static func walkToleranceLabel(forMinutes minutes: Int) -> String {
        minutes == noWalkLimit ? "Walk any distance" : "Walk up to \(minutes) min"
    }

    /// `enabledModes` without walk/bike, which are never timetabled.
    var allowedTransitModes: Set<TransitMode> {
        enabledModes.filter(\.isTransit)
    }
}
