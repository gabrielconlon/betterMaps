import XCTest
@testable import CustomMapApp

/// The Apple Maps rows in search: the type-ahead list with the full search's
/// items folded in. Strings stand in for completions, (name, km) for items.
final class PlaceSuggestionTests: XCTestCase {
    private typealias Row = PlaceSuggestion<String, (name: String, km: Double)>

    private func merge(_ completions: [String], _ items: [(name: String, km: Double)]) -> [String] {
        Row.merge(completions: completions, title: { $0 },
                  items: items, name: { $0.name }, distance: { $0.km })
            .map { row in
                switch row {
                case .completion(let title): "c:\(title)"
                case .item(let item): "i:\(item.name)"
                }
            }
    }

    func testEveryCompletionIsListedInApplesOrder() {
        XCTAssertEqual(merge(["Dooleys of Edmondstown", "Dooley's Hotel", "Dooleys Pub"], []),
                       ["c:Dooleys of Edmondstown", "c:Dooley's Hotel", "c:Dooleys Pub"])
    }

    func testAnItemReplacesItsCompletionInPlace() {
        XCTAssertEqual(merge(["Dooleys Pub", "Dooley's Hotel"], [(name: "Dooleys Hotel", km: 150)]),
                       ["c:Dooleys Pub", "i:Dooleys Hotel"])
    }

    func testUnmatchedItemsFollowNearestFirst() {
        XCTAssertEqual(merge(["Dooleys Pub"], [(name: "Far", km: 90), (name: "Near", km: 2)]),
                       ["c:Dooleys Pub", "i:Near", "i:Far"])
    }

    func testWithNoCompletionsTheSearchStillShows() {
        XCTAssertEqual(merge([], [(name: "Dooleys of Edmondstown", km: 60)]), ["i:Dooleys of Edmondstown"])
    }

    func testMatchKeyIgnoresCaseAndPunctuation() {
        XCTAssertEqual(Row.matchKey("Dooley’s Hotel"), Row.matchKey("dooleys hotel"))
    }
}
