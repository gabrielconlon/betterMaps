import CoreLocation

/// The map pin for an open search result's card (`MapCanvas.searchPin`).
public struct SearchPin: Equatable, Sendable {
    public let name: String
    public let coordinate: CLLocationCoordinate2D

    public init(name: String, coordinate: CLLocationCoordinate2D) {
        self.name = name
        self.coordinate = coordinate
    }

    public static func == (lhs: SearchPin, rhs: SearchPin) -> Bool {
        lhs.name == rhs.name
            && lhs.coordinate.latitude == rhs.coordinate.latitude
            && lhs.coordinate.longitude == rhs.coordinate.longitude
    }
}
