import Foundation

public enum LayerKind: String, CaseIterable, Identifiable, Sendable {
    case places = "places"
    case waypointPath = "waypoints"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .places: return "Places"
        case .waypointPath: return "Trails"
        }
    }

    public var systemImage: String {
        switch self {
        case .places: return "mappin.and.ellipse"
        case .waypointPath: return "point.topleft.down.to.point.bottomright.curvepath"
        }
    }

    public var description: String {
        switch self {
        case .places: return "Pins for spots you want to remember"
        case .waypointPath: return "Walks you draw on the map"
        }
    }
}
