import SwiftUI
import MapKit

/// Waypoint-path trails as polylines, one stroke per segment.
public struct TrailsLayerContent: MapContent {
    public let trails: [TrailLite]

    public init(trails: [TrailLite]) {
        self.trails = trails
    }

    public var body: some MapContent {
        ForEach(trails) { trail in
            let strokeColor = Color(hex: trail.colorHex) ?? .red
            ForEach(Array(trail.segments.enumerated()), id: \.offset) { _, segment in
                MapPolyline(coordinates: segment.coordinates)
                    .stroke(strokeColor, lineWidth: trail.lineWidth)
            }
        }
    }
}
