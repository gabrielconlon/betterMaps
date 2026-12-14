import Foundation
import MapKit

/// Apple Maps' own type-ahead list. `MKLocalSearch` with a name like
/// "Dooleys" treats the query as a request for one business and answers with
/// that single direct hit, so the sheet only ever showed one Apple Maps row.
/// `MKLocalSearchCompleter` is what Apple Maps lists while you type: every
/// business and address the fragment could mean, ranked with the region
/// (here, around the user) weighted in. It is built for a call per keystroke.
@MainActor
final class PlaceCompleter: NSObject, MKLocalSearchCompleterDelegate {
    private let completer = MKLocalSearchCompleter()
    /// Called with each new list for the fragment last passed to `update`.
    var onResults: ((_ fragment: String, _ results: [MKLocalSearchCompletion]) -> Void)?

    /// Biases the list towards places within roughly 50 km of the user,
    /// without excluding the rest of the country (the region is a hint).
    static let regionSpan = MKCoordinateSpan(latitudeDelta: 0.5, longitudeDelta: 0.5)

    override init() {
        super.init()
        completer.delegate = self
        // No `.query` rows ("Dooleys near me"): every row is a place you can open.
        completer.resultTypes = [.pointOfInterest, .address]
    }

    func update(fragment: String, near location: CLLocationCoordinate2D?) {
        if let location {
            completer.region = MKCoordinateRegion(center: location, span: Self.regionSpan)
        }
        completer.queryFragment = fragment
    }

    func cancel() {
        completer.cancel()
        completer.queryFragment = ""
    }

    // The completer calls its delegate on the thread it was made on: main.
    // Reads `self.completer`, not the argument, so nothing non-Sendable
    // crosses into the main-actor closure.
    nonisolated func completerDidUpdateResults(_: MKLocalSearchCompleter) {
        MainActor.assumeIsolated {
            onResults?(completer.queryFragment, completer.results)
        }
    }

    nonisolated func completer(_: MKLocalSearchCompleter, didFailWithError _: Error) {
        MainActor.assumeIsolated {
            // A failed fragment (often just throttling) leaves an empty list,
            // and the `MKLocalSearch` results still show.
            onResults?(completer.queryFragment, [])
        }
    }
}

/// One Apple Maps row in the search list: either a type-ahead suggestion
/// (resolved to a map item when tapped) or a full search result.
enum PlaceSuggestion<Completion, Item> {
    case completion(Completion)
    case item(Item)

    /// Builds the list: the completer's rows in Apple's order, each swapped
    /// for the full search's item of the same name where there is one (it
    /// already has a coordinate, so no second lookup on tap), then the full
    /// search's remaining items, nearest first.
    static func merge(completions: [Completion], title: (Completion) -> String,
                      items: [Item], name: (Item) -> String?,
                      distance: (Item) -> Double?) -> [PlaceSuggestion] {
        var unused = items
        var merged: [PlaceSuggestion] = completions.map { completion in
            let key = matchKey(title(completion))
            if let index = unused.firstIndex(where: { name($0).map(matchKey) == key }) {
                return .item(unused.remove(at: index))
            }
            return .completion(completion)
        }
        merged += unused
            .sorted { (distance($0) ?? .infinity) < (distance($1) ?? .infinity) }
            .map(PlaceSuggestion.item)
        return merged
    }

    /// "Dooley's Hotel" and "Dooleys hotel" are the same row.
    static func matchKey(_ name: String) -> String {
        name.lowercased()
            .filter { $0.isLetter || $0.isNumber }
    }
}
