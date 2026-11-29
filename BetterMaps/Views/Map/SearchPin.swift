import CoreLocation

/// The map pin for an open search result's card (`MapCanvas.searchPin`).
struct SearchPin: Equatable {
    let name: String
    let coordinate: CLLocationCoordinate2D

    static func == (lhs: SearchPin, rhs: SearchPin) -> Bool {
        lhs.name == rhs.name
            && lhs.coordinate.latitude == rhs.coordinate.latitude
            && lhs.coordinate.longitude == rhs.coordinate.longitude
    }
}
