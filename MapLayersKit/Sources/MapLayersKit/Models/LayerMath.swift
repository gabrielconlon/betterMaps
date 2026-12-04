import Foundation

// MARK: - Lightweight value snapshots
//
// `Layer` and `Place` are SwiftData models (main-actor bound, reference
// semantics). The filtering math below never needs the model objects — only
// a handful of fields — so it operates on these `Sendable` snapshots. That
// lets the math run anywhere (background tasks, tests without a container)
// and keeps `LayerMath` free of main-actor requirements.

public struct LayerLite: Sendable, Hashable, Identifiable {
    public let id: UUID
    public let name: String
    public let colorHex: String
    public let symbolName: String
    public let isVisible: Bool
    public let kind: LayerKind
    public let sortOrder: Int
    /// Pinned to the top of the layers panel.
    public let isFavorite: Bool

    public init(id: UUID, name: String, colorHex: String = "#FF3B30", symbolName: String = "mappin",
         isVisible: Bool = true, kind: LayerKind = .places, sortOrder: Int = 0, isFavorite: Bool = false) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.symbolName = symbolName
        self.isVisible = isVisible
        self.kind = kind
        self.sortOrder = sortOrder
        self.isFavorite = isFavorite
    }
}

public struct PlaceLite: Sendable, Hashable, Identifiable {
    public let id: UUID
    public let name: String
    public let latitude: Double
    public let longitude: Double
    /// Ids of every layer (tag or trail group) this place belongs to.
    public let layerIds: [UUID]
    /// Mirrors `Place.isWaypointEndpoint`.
    public let isEndpoint: Bool
    public let pathId: UUID?
    public let sortIndex: Int
    public let createdAt: Date

    public init(id: UUID, name: String, latitude: Double = 0, longitude: Double = 0, layerIds: [UUID] = [],
         isEndpoint: Bool = false, pathId: UUID? = nil, sortIndex: Int = 0, createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.layerIds = layerIds
        self.isEndpoint = isEndpoint
        self.pathId = pathId
        self.sortIndex = sortIndex
        self.createdAt = createdAt
    }
}

/// How a tag selection matches places.
public enum TagMatch: String, CaseIterable, Identifiable, Sendable {
    /// A place shows when it has at least one selected tag.
    case any
    /// A place shows only when it has every selected tag.
    case all

    public var id: String { rawValue }

    /// User-facing label ("Any" / "All"); the stored value is `rawValue`.
    public var title: String {
        switch self {
        case .any: return "Any"
        case .all: return "All"
        }
    }
}

/// Everything that decides which saved places and trails are drawn: the tag
/// selection and the two always-available layer switches.
public struct PlaceFilter: Sendable, Equatable {
    /// Selected tag ids (place-kind layers): the tags that are on. Empty
    /// shows no tagged place, only untagged ones.
    public var tagIds: Set<UUID> = []
    public var match: TagMatch = .any
    /// The Places layer. Off hides every place pin, trail endpoints included.
    public var showPlaces = true
    /// The Trails layer. Off hides every trail and its endpoints.
    public var showTrails = true

    public init(tagIds: Set<UUID> = [], match: TagMatch = .any, showPlaces: Bool = true, showTrails: Bool = true) {
        self.tagIds = tagIds
        self.match = match
        self.showPlaces = showPlaces
        self.showTrails = showTrails
    }

    /// No tags on: the default, and what a fresh install starts with.
    public static let noTags = PlaceFilter()
}

/// A place that passed the filter, annotated with how many selected tags it
/// has and which layer styles its pin.
public struct MatchedPlace: Sendable, Identifiable, Equatable {
    public let place: PlaceLite
    /// Number of *selected* tags the place has. 0 with no selection and for
    /// a trail-only endpoint.
    public let matchCount: Int
    /// The tag that colours the pin: the lowest-`sortOrder` selected tag the
    /// place has, or with no selection its lowest-`sortOrder` tag. A
    /// trail-only endpoint is styled by its trail group.
    public let pinLayerId: UUID?
    /// Draw the overlap ring: Match Any with two or more selected tags. In
    /// Match All every shown place has every selected tag, so a ring would
    /// be noise.
    public let showsOverlap: Bool
    public var id: UUID { place.id }

    public init(place: PlaceLite, matchCount: Int, pinLayerId: UUID?, showsOverlap: Bool = false) {
        self.place = place
        self.matchCount = matchCount
        self.pinLayerId = pinLayerId
        self.showsOverlap = showsOverlap
    }
}

// MARK: - LayerMath

/// Pure tag and layer filtering math. No SwiftData, no actors, no state.
///
/// Layers of kind `.places` are **tags** (many-to-many with places); layers
/// of kind `.waypointPath` are **trail groups**. A tag's `isVisible` no
/// longer filters anything: the selection in `PlaceFilter` does.
public enum LayerMath {

    /// Ids of every tag (layer of kind `.places`).
    public static func tagIds(_ layers: [LayerLite]) -> Set<UUID> {
        Set(layers.filter { $0.kind == .places }.map(\.id))
    }

    /// Ids of every trail group (layer of kind `.waypointPath`).
    public static func trailGroupIds(_ layers: [LayerLite]) -> Set<UUID> {
        Set(layers.filter { $0.kind == .waypointPath }.map(\.id))
    }

    /// Ids of trail groups that are drawn: the group is visible and the
    /// Trails layer is on.
    public static func visibleTrailLayerIds(_ layers: [LayerLite], showTrails: Bool = true) -> Set<UUID> {
        guard showTrails else { return [] }
        return Set(layers.filter { $0.kind == .waypointPath && $0.isVisible }.map(\.id))
    }

    /// The selection with ids of deleted (or non-tag) layers removed.
    public static func effectiveSelection(_ filter: PlaceFilter, layers: [LayerLite]) -> Set<UUID> {
        filter.tagIds.isEmpty ? [] : filter.tagIds.intersection(tagIds(layers))
    }

    /// How many of `ids` the place belongs to.
    public static func matchCount(_ place: PlaceLite, visible ids: Set<UUID>) -> Int {
        place.layerIds.reduce(0) { ids.contains($1) ? $0 + 1 : $0 }
    }

    /// Applies the tag filter and the layer switches.
    ///
    /// - Places layer off: nothing is returned.
    /// - No tags selected: no tagged place shows; untagged places do, since
    ///   they belong to no layer that could switch them on. Layers start off,
    ///   so the panel's empty circles and the map agree.
    /// - `.any`: places with at least one selected tag.
    /// - `.all`: places with every selected tag.
    /// - Untagged places are hidden while a selection exists.
    /// - Trail rule: a place whose layers are all trail groups is a trail
    ///   point, not a saved place. It is drawn only when it is an endpoint of
    ///   a visible trail group with the Trails layer on, whatever the tag
    ///   selection. Intermediate waypoints feed the polyline, not the pins.
    ///
    /// Input order is preserved.
    public static func filter(_ places: [PlaceLite], layers: [LayerLite], filter: PlaceFilter) -> [MatchedPlace] {
        guard filter.showPlaces else { return [] }
        let tags = tagIds(layers)
        let trailGroups = trailGroupIds(layers)
        let selected = effectiveSelection(filter, layers: layers)
        let visibleTrails = visibleTrailLayerIds(layers, showTrails: filter.showTrails)
        let sortOrderById: [UUID: Int] = Dictionary(layers.map { ($0.id, $0.sortOrder) },
                                                    uniquingKeysWith: { first, _ in first })

        var result: [MatchedPlace] = []
        result.reserveCapacity(places.count)

        for place in places {
            let passesTags = passesTagRule(place, tags: tags, trailGroups: trailGroups,
                                           selected: selected, match: filter.match)
            let passesTrail = place.isEndpoint && matchCount(place, visible: visibleTrails) > 0
            guard passesTags || passesTrail else { continue }

            let selectedCount = matchCount(place, visible: selected)
            let pin = lowest(of: place, in: selected.isEmpty ? tags : selected, sortOrderById: sortOrderById)
                ?? lowest(of: place, in: tags, sortOrderById: sortOrderById)
                ?? lowest(of: place, in: visibleTrails, sortOrderById: sortOrderById)
            result.append(MatchedPlace(
                place: place,
                matchCount: selectedCount,
                pinLayerId: pin,
                showsOverlap: filter.match == .any && selectedCount >= 2
            ))
        }
        return result
    }

    /// Number of saved places the tag selection matches, ignoring the
    /// Places switch and trail endpoints (for "N places match").
    public static func matchingPlaceCount(_ places: [PlaceLite], layers: [LayerLite], filter: PlaceFilter) -> Int {
        let tags = tagIds(layers)
        let trailGroups = trailGroupIds(layers)
        let selected = effectiveSelection(filter, layers: layers)
        return places.reduce(0) {
            passesTagRule($1, tags: tags, trailGroups: trailGroups, selected: selected, match: filter.match)
                ? $0 + 1 : $0
        }
    }

    /// The lowest-`sortOrder` tag (selected first) the place has.
    public static func pinTag(for place: PlaceLite, layers: [LayerLite], filter: PlaceFilter) -> UUID? {
        let sortOrderById: [UUID: Int] = Dictionary(layers.map { ($0.id, $0.sortOrder) },
                                                    uniquingKeysWith: { first, _ in first })
        let selected = effectiveSelection(filter, layers: layers)
        let tags = tagIds(layers)
        return lowest(of: place, in: selected.isEmpty ? tags : selected, sortOrderById: sortOrderById)
            ?? lowest(of: place, in: tags, sortOrderById: sortOrderById)
    }

    // MARK: Private

    private static func passesTagRule(_ place: PlaceLite, tags: Set<UUID>, trailGroups: Set<UUID>,
                                      selected: Set<UUID>, match: TagMatch) -> Bool {
        let tagCount = matchCount(place, visible: tags)
        // Only in trail groups: a trail point, handled by the trail rule.
        if tagCount == 0, matchCount(place, visible: trailGroups) > 0 { return false }
        if selected.isEmpty { return tagCount == 0 }
        let selectedCount = matchCount(place, visible: selected)
        switch match {
        case .any: return selectedCount > 0
        case .all: return selectedCount == selected.count
        }
    }

    private static func lowest(of place: PlaceLite, in ids: Set<UUID>, sortOrderById: [UUID: Int]) -> UUID? {
        guard !ids.isEmpty else { return nil }
        return place.layerIds
            .filter { ids.contains($0) }
            .min { (sortOrderById[$0] ?? .max, $0.uuidString) < (sortOrderById[$1] ?? .max, $1.uuidString) }
    }
}
