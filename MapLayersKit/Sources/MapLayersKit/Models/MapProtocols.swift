import Foundation

// MARK: - Feeding the map from another app's models
//
// `PlaceLite` and `LayerLite` are the value snapshots everything in this
// package draws from. These two protocols let another app's own models feed
// the map without knowing anything about BetterMaps' types: conform a model
// (or a small wrapper) to `MapPlace` / `MapLayer`, build the snapshots with
// the initialisers below and hand them to `MapContentStore.update`.
//
// BetterMaps itself does not use them. Its SwiftData models are bridged by
// the `init(_ layer: Layer)` / `init(_ place: Place)` initialisers in the
// app (`LayerMath+SwiftData.swift`), which carry more fields.

/// A place another app wants drawn on the map: one pin.
///
/// Lets another app's models feed the map without BetterMaps' types.
/// BetterMaps itself does not use it.
public protocol MapPlace {
    var mapID: UUID { get }
    var mapName: String { get }
    var mapLatitude: Double { get }
    var mapLongitude: Double { get }
    /// Ids of every `MapLayer` the place belongs to. The first matching
    /// layer by `mapSortOrder` colours the pin.
    var mapLayerIDs: [UUID] { get }
}

/// A layer (a tag or category) another app wants on the map: it gives its
/// places a colour and a glyph, and can be switched on in a `PlaceFilter`.
///
/// Lets another app's models feed the map without BetterMaps' types.
/// BetterMaps itself does not use it.
public protocol MapLayer {
    var mapID: UUID { get }
    var mapName: String { get }
    /// `"#RRGGBB"`, as `Color(hex:)` reads it.
    var mapColorHex: String { get }
    /// An SF Symbol name.
    var mapSymbolName: String { get }
    var mapSortOrder: Int { get }
}

public extension PlaceLite {
    /// A snapshot of another app's place. The fields `MapPlace` does not
    /// carry (`isEndpoint`, `pathId`, `sortIndex`, `createdAt`) take the
    /// defaults of `init(id:name:latitude:longitude:layerIds:...)`.
    init(_ place: some MapPlace) {
        self.init(id: place.mapID,
                  name: place.mapName,
                  latitude: place.mapLatitude,
                  longitude: place.mapLongitude,
                  layerIds: place.mapLayerIDs)
    }
}

public extension LayerLite {
    /// A snapshot of another app's layer: always of kind `.places` (a tag)
    /// and visible; `isFavorite` takes its default.
    init(_ layer: some MapLayer) {
        self.init(id: layer.mapID,
                  name: layer.mapName,
                  colorHex: layer.mapColorHex,
                  symbolName: layer.mapSymbolName,
                  isVisible: true,
                  kind: .places,
                  sortOrder: layer.mapSortOrder)
    }
}
