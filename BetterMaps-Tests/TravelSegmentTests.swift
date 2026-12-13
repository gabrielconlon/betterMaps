import XCTest
@testable import CustomMapApp

/// The directions mode picker: Walk, Transit and Cycle, any combination on.
final class TravelSegmentTests: XCTestCase {
    private func prefs(modes: Set<TransitMode> = [.bus, .luas, .dart, .rail],
                       bike: Bool = false) -> DirectionsPreferencesSnapshot {
        DirectionsPreferencesSnapshot.default.replacing(enabledModes: modes, allowBikeDirect: bike)
    }

    func testSelectedReadsThePreferences() {
        XCTAssertEqual(TravelSegment.selected(prefs: prefs(), walkDirect: true), [.walk, .transit])
        XCTAssertEqual(TravelSegment.selected(prefs: prefs(modes: [], bike: true), walkDirect: false), [.cycle])
        XCTAssertEqual(TravelSegment.selected(prefs: prefs(modes: [.dart], bike: true), walkDirect: true),
                       [.walk, .transit, .cycle])
    }

    func testTheLastSegmentOnStaysOn() {
        XCTAssertNil(TravelSegment.toggling(.transit, prefs: prefs(), walkDirect: false, parkedNetworks: []))
        XCTAssertNil(TravelSegment.toggling(.walk, prefs: prefs(modes: []), walkDirect: true, parkedNetworks: []))
    }

    func testCycleTurnsOnAlongsideTransit() throws {
        let toggled = try XCTUnwrap(TravelSegment.toggling(.cycle, prefs: prefs(), walkDirect: true, parkedNetworks: []))
        XCTAssertTrue(toggled.prefs.allowBikeDirect)
        XCTAssertEqual(toggled.prefs.allowedTransitModes, [.bus, .luas, .dart, .rail], "networks untouched")
        XCTAssertTrue(toggled.walkDirect)
    }

    func testTransitOffParksTheTickedNetworksAndOnBringsThemBack() throws {
        let off = try XCTUnwrap(TravelSegment.toggling(.transit, prefs: prefs(modes: [.luas, .dart]),
                                                       walkDirect: true, parkedNetworks: []))
        XCTAssertTrue(off.prefs.allowedTransitModes.isEmpty)
        XCTAssertEqual(off.parkedNetworks, [.luas, .dart])

        let on = try XCTUnwrap(TravelSegment.toggling(.transit, prefs: off.prefs, walkDirect: true,
                                                      parkedNetworks: off.parkedNetworks))
        XCTAssertEqual(on.prefs.allowedTransitModes, [.luas, .dart])
        XCTAssertTrue(on.parkedNetworks.isEmpty)
    }

    func testTransitOnWithNothingParkedBringsEveryNetwork() throws {
        let on = try XCTUnwrap(TravelSegment.toggling(.transit, prefs: prefs(modes: []), walkDirect: true,
                                                      parkedNetworks: []))
        XCTAssertEqual(on.prefs.allowedTransitModes, [.bus, .luas, .dart, .rail])
    }

    func testWalkIsADeviceSettingNotAPreference() throws {
        let toggled = try XCTUnwrap(TravelSegment.toggling(.walk, prefs: prefs(), walkDirect: true, parkedNetworks: []))
        XCTAssertFalse(toggled.walkDirect)
        XCTAssertEqual(toggled.prefs, prefs())
    }

    func testWalkOffDropsOnlyTheWalkTheWholeWayOption() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        func leg(_ mode: TransitMode, _ id: String) -> Leg {
            Leg(id: id, mode: mode, fromName: "A", toName: "B", start: start,
                end: start.addingTimeInterval(600), durationSeconds: 600)
        }
        let walkOnly = Itinerary(id: "walk", legs: [leg(.walk, "w")], start: start, end: start.addingTimeInterval(600),
                                 durationSeconds: 600, transfers: 0, walkSeconds: 600, bikeSeconds: 0)
        let bus = Itinerary(id: "bus", legs: [leg(.walk, "w1"), leg(.bus, "b")], start: start,
                            end: start.addingTimeInterval(1200), durationSeconds: 1200, transfers: 0,
                            walkSeconds: 600, bikeSeconds: 0)
        XCTAssertEqual(DirectionsViewModel.offered([walkOnly, bus], walkDirect: true).map(\.id), ["walk", "bus"])
        XCTAssertEqual(DirectionsViewModel.offered([walkOnly, bus], walkDirect: false).map(\.id), ["bus"])
    }
}
