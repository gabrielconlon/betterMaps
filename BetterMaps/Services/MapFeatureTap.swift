import Foundation
import MapKit
import SwiftUI

/// What a tap on one of Apple's own labelled map features does.
///
/// A tap on empty map looks up the nearest point of interest to the finger,
/// and in a dense place that is often not the one whose label is under it:
/// at Kildare Village a tap on the "Kildare Village" label opened "Castore
/// Outlet Store", a shop with no label at that zoom whose point sat nearer
/// the finger than the village's icon. So every labelled place Apple draws
/// is a selectable feature, and the feature itself, not the tap point, says
/// which place opens.
enum MapFeatureTap {
    enum Route: Equatable {
        /// A station or stop icon: our timetable for it (see `TransitLayerStore.nearestStop`).
        case transitStop
        /// Any other labelled place: that place, resolved from the feature.
        case place
    }

    /// Points of interest and physical features (a lake, a hill) have one
    /// place behind their label. Territory labels (towns, counties) cover an
    /// area, so a tap there stays a plain map tap.
    static func isSelectable(_ kind: MapFeature.FeatureKind) -> Bool {
        kind != .territory
    }

    static func route(for category: MKPointOfInterestCategory?) -> Route {
        category == .publicTransport ? .transitStop : .place
    }

    /// How long after a feature tap the map's plain tap handler stands down.
    /// Both see the same touch, in either order, and the plain one must not
    /// look up (or, on the Mac, close) what the feature tap opened.
    static let plainTapQuietPeriod: Duration = .milliseconds(500)

    static func plainTapStandsDown(featureTapAt: ContinuousClock.Instant?,
                                   now: ContinuousClock.Instant = .now) -> Bool {
        guard let featureTapAt else { return false }
        return now - featureTapAt < plainTapQuietPeriod
    }
}
