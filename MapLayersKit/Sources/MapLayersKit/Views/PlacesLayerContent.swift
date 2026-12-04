import SwiftUI
import MapKit

/// Saved places and far-zoom clusters. Value inputs only.
public struct PlacesLayerContent: MapContent {
    public let places: [MatchedPlace]
    public let clusters: [ClusterLite]
    public let layersById: [UUID: LayerLite]
    public let size: AnnotationSize
    public let onTapPlace: (UUID) -> Void
    public let onTapCluster: (ClusterLite) -> Void

    public init(places: [MatchedPlace], clusters: [ClusterLite], layersById: [UUID: LayerLite],
                size: AnnotationSize, onTapPlace: @escaping (UUID) -> Void,
                onTapCluster: @escaping (ClusterLite) -> Void) {
        self.places = places
        self.clusters = clusters
        self.layersById = layersById
        self.size = size
        self.onTapPlace = onTapPlace
        self.onTapCluster = onTapCluster
    }

    public var body: some MapContent {
        ForEach(places) { matched in
            let layer = matched.pinLayerId.flatMap { layersById[$0] }
            let color = layer.flatMap { Color(hex: $0.colorHex) } ?? .red
            Annotation(size == .dot ? "" : matched.place.name,
                       coordinate: CLLocationCoordinate2D(latitude: matched.place.latitude,
                                                          longitude: matched.place.longitude)) {
                PlaceAnnotationView(color: color,
                                    symbol: layer?.symbolName ?? "mappin",
                                    name: matched.place.name,
                                    overlapCount: matched.showsOverlap ? matched.matchCount : 0,
                                    size: size)
                    .onTapGesture { onTapPlace(matched.place.id) }
            }
        }

        ForEach(clusters) { cluster in
            Annotation("", coordinate: cluster.coordinate) {
                ClusterBubble(cluster: cluster, onTap: onTapCluster)
            }
        }
    }
}
