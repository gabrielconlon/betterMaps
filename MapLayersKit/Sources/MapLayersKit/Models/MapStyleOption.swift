import SwiftUI
import MapKit

/// The base map style. Persisted by raw value under `@AppStorage("mapStyle")`.
public enum MapStyleOption: String, CaseIterable, Identifiable, Sendable {
    case standard = "Standard"
    case muted = "Muted"
    case satellite = "Satellite"
    case hybrid = "Hybrid"

    public static let storageKey = "mapStyle"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .standard: return "map"
        case .muted: return "map.fill"
        case .satellite: return "globe.europe.africa.fill"
        case .hybrid: return "square.3.layers.3d.top.filled"
        }
    }

    public var mapStyle: MapStyle {
        switch self {
        case .standard:
            return .standard(elevation: .realistic, pointsOfInterest: .all, showsTraffic: false)
        case .muted:
            return .standard(elevation: .realistic, emphasis: .muted, pointsOfInterest: .all, showsTraffic: false)
        case .satellite:
            return .imagery(elevation: .realistic)
        case .hybrid:
            return .hybrid(elevation: .realistic, pointsOfInterest: .all, showsTraffic: false)
        }
    }
}
