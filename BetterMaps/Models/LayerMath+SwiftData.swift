import Foundation
import SwiftData

// MARK: - Snapshots from SwiftData models

extension LayerLite {
    @MainActor
    init(_ layer: Layer) {
        self.init(id: layer.id,
                  name: layer.name,
                  colorHex: layer.colorHex,
                  symbolName: layer.symbolName,
                  isVisible: layer.isVisible,
                  kind: layer.kind,
                  sortOrder: layer.sortOrder,
                  isFavorite: layer.isFavorite)
    }
}

extension PlaceLite {
    @MainActor
    init(_ place: Place) {
        self.init(id: place.id,
                  name: place.name,
                  latitude: place.latitude,
                  longitude: place.longitude,
                  layerIds: (place.layers ?? []).map(\.id),
                  isEndpoint: place.isWaypointEndpoint,
                  pathId: place.pathId,
                  sortIndex: place.sortIndex,
                  createdAt: place.createdAt)
    }
}
