import Foundation
import Observation

/// The tag selection that filters saved places: which tags are picked and
/// whether a place needs any or all of them. A selected tag is a layer that
/// is on; an empty selection shows no tagged place.
///
/// Persisted in UserDefaults:
/// - `tagFilterIds`: JSON array of uuid strings.
/// - `tagMatchMode`: `"any"` or `"all"` (`TagMatch.rawValue`; display
///   strings live in `TagMatch.title`).
///
/// Replaces `LayerFilterViewModel`, whose filter was "show the place layers
/// that are visible" plus an Any/All mode under `layerFilterMode`. The first
/// time tags are known, `migrateIfNeeded(tags:)` turns that state into an
/// equivalent selection so the map shows the same places after the upgrade.
@Observable
@MainActor
public final class TagFilter {
    public nonisolated static let idsKey = "tagFilterIds"
    public nonisolated static let matchKey = "tagMatchMode"
    /// Pre-tags Any/All mode: "Any Layer" or "All Layers".
    public nonisolated static let legacyModeKey = "layerFilterMode"
    public nonisolated static let legacyAllValue = "All Layers"
    /// Set once the one-time migration has run.
    public nonisolated static let migratedKey = "tagFilterMigrated"

    public var selectedTagIds: Set<UUID> {
        didSet { if selectedTagIds != oldValue { persistIds() } }
    }

    public var match: TagMatch {
        didSet { if match != oldValue { defaults.set(match.rawValue, forKey: Self.matchKey) } }
    }

    @ObservationIgnored private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.selectedTagIds = Self.readIds(from: defaults)
        self.match = defaults.string(forKey: Self.matchKey).flatMap(TagMatch.init(rawValue:)) ?? .any
    }

    public var hasSelection: Bool { !selectedTagIds.isEmpty }

    public func isSelected(_ id: UUID) -> Bool { selectedTagIds.contains(id) }

    public func toggle(_ id: UUID) {
        if selectedTagIds.contains(id) { selectedTagIds.remove(id) } else { selectedTagIds.insert(id) }
    }

    public func clear() { selectedTagIds = [] }

    /// Drops ids of tags that no longer exist. Skipped while no tags are
    /// known, so a store that has not loaded yet cannot wipe the selection.
    public func prune(existingTagIds: Set<UUID>) {
        guard !existingTagIds.isEmpty else { return }
        let kept = selectedTagIds.intersection(existingTagIds)
        if kept != selectedTagIds { selectedTagIds = kept }
    }

    /// One-time upgrade from per-layer visibility to a tag selection.
    ///
    /// - The selection becomes the tags that were visible, so the same places
    ///   show. If none was visible, the selection is empty (layers off).
    /// - Match is `.all` when the old mode was "All Layers", else `.any`.
    ///   Every tag visible used to show every place whatever the mode, so
    ///   that case selects every tag with `.any`.
    /// - The old key is removed and a flag stops it running again.
    ///
    /// Waits (does nothing) until at least one tag exists, so a store still
    /// syncing its first records is not migrated as "no tags".
    public func migrateIfNeeded(tags: [LayerLite]) {
        guard !defaults.bool(forKey: Self.migratedKey) else { return }
        let placeTags = tags.filter { $0.kind == .places }
        guard !placeTags.isEmpty else { return }

        let visible = Set(placeTags.filter(\.isVisible).map(\.id))
        let everyTagVisible = visible.count == placeTags.count
        selectedTagIds = visible
        match = !everyTagVisible && defaults.string(forKey: Self.legacyModeKey) == Self.legacyAllValue ? .all : .any
        defaults.removeObject(forKey: Self.legacyModeKey)
        defaults.set(true, forKey: Self.migratedKey)
    }

    // MARK: - Persistence

    private func persistIds() {
        let raw = selectedTagIds.map(\.uuidString).sorted()
        if let data = try? JSONEncoder().encode(raw), let json = String(data: data, encoding: .utf8) {
            defaults.set(json, forKey: Self.idsKey)
        }
    }

    public nonisolated static func readIds(from defaults: UserDefaults) -> Set<UUID> {
        guard let json = defaults.string(forKey: idsKey),
              let data = json.data(using: .utf8),
              let raw = try? JSONDecoder().decode([String].self, from: data) else { return [] }
        return Set(raw.compactMap(UUID.init(uuidString:)))
    }
}
