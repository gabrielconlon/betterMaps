import XCTest
import MapKit
import SwiftUI
@testable import CustomMapApp

/// A tap on one of Apple's labelled places opens that place. At Kildare
/// Village a tap on the village's label opened an unlabelled shop whose
/// point sat nearer the finger, because only station icons were selectable
/// and everything else went through the nearest-place lookup.
final class MapFeatureTapTests: XCTestCase {

    func testLabelledPlacesAreSelectableButTownNamesAreNot() {
        XCTAssertTrue(MapFeatureTap.isSelectable(.pointOfInterest))
        XCTAssertTrue(MapFeatureTap.isSelectable(.physicalFeature))
        XCTAssertFalse(MapFeatureTap.isSelectable(.territory))
    }

    func testStationsStillOpenTheTimetable() {
        XCTAssertEqual(MapFeatureTap.route(for: .publicTransport), .transitStop)
    }

    func testShopsAndOtherPlacesOpenThemselves() {
        XCTAssertEqual(MapFeatureTap.route(for: .store), .place)
        XCTAssertEqual(MapFeatureTap.route(for: .restaurant), .place)
        XCTAssertEqual(MapFeatureTap.route(for: nil), .place)
    }

    func testPlainTapStandsDownJustAfterAFeatureTap() {
        let tapped = ContinuousClock.now
        XCTAssertTrue(MapFeatureTap.plainTapStandsDown(featureTapAt: tapped, now: tapped + .milliseconds(100)))
        XCTAssertFalse(MapFeatureTap.plainTapStandsDown(featureTapAt: tapped, now: tapped + .seconds(1)))
        XCTAssertFalse(MapFeatureTap.plainTapStandsDown(featureTapAt: nil))
    }

    func testFeatureLookupIsStillAMapCard() {
        let coordinate = CLLocationCoordinate2D(latitude: 53.17, longitude: -6.91)
        XCTAssertTrue(ActiveSheet.poiLookup(coordinate, feature: nil).isMapCard)
    }
}
