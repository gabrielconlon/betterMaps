import SwiftUI
import MapKit
import Observation

@Observable
@MainActor
class SearchState {
    var searchText: String = ""
    var searchResults: [MKMapItem] = []
    /// Apple Maps' type-ahead rows for what is typed (`PlaceCompleter`).
    var completions: [MKLocalSearchCompletion] = []
    var placeSearchResults: [Place] = []
    var transitSearchResults: [TransitStop] = []
    var routeSearchResults: [TransitRoute] = []
    var showSearchResults: Bool = false
    /// True from the first keystroke of a query until its results land.
    var isSearching: Bool = false

    var hasAnyResults: Bool {
        !placeSearchResults.isEmpty || !transitSearchResults.isEmpty
            || !routeSearchResults.isEmpty || !searchResults.isEmpty
            || !completions.isEmpty
    }

    typealias POIRow = PlaceSuggestion<MKLocalSearchCompletion, MKMapItem>

    /// The Apple Maps rows: the type-ahead list with full search results
    /// folded in (see `PlaceSuggestion.merge`).
    var poiRows: [POIRow] {
        let origin = lastLocation.map { CLLocation(latitude: $0.latitude, longitude: $0.longitude) }
        return POIRow.merge(completions: completions, title: \.title,
                            items: searchResults, name: \.name,
                            distance: { item in origin.map { item.placemark.location?.distance(from: $0) ?? .infinity } })
    }

    @ObservationIgnored private let completer = PlaceCompleter()
    @ObservationIgnored private var lastLocation: CLLocationCoordinate2D?

    init() {
        completer.onResults = { [weak self] fragment, results in
            guard let self else { return }
            // A list for a fragment that is no longer typed would flash
            // stale rows under the new text.
            guard fragment == self.searchText.trimmingCharacters(in: .whitespaces) else { return }
            self.completions = results
        }
    }

    /// Cancellable task for debounced live search
    private var liveSearchTask: Task<Void, Never>?

    // MARK: - Search Section Ordering (Serial Position Effect)

    enum SearchSection: CaseIterable {
        case places, routes, transitStops, pois
    }

    var orderedSections: [SearchSection] {
        let trimmed = searchText.trimmingCharacters(in: .whitespaces)
        let lower = trimmed.lowercased()

        // Route number pattern: digits optionally followed by 1-2 letters (39A, 145, 15B, C1)
        let isRouteNumber = trimmed.range(of: #"^\d+[A-Za-z]{0,2}$"#, options: .regularExpression) != nil
        // Known transit keywords
        let transitKeywords = ["dart", "luas", "green line", "red line"]
        let isTransitKeyword = transitKeywords.contains(where: { lower.contains($0) })

        if isRouteNumber || isTransitKeyword {
            return [.routes, .transitStops, .places, .pois]
        }

        // Exact saved place name match
        if placeSearchResults.contains(where: { $0.name.lowercased() == lower }) {
            return [.places, .routes, .transitStops, .pois]
        }

        // Default order
        return [.places, .routes, .transitStops, .pois]
    }

    // MARK: - Search

    func performSearch(places: [Place], transit: TransitLayerStore, userLocation: CLLocationCoordinate2D?) async {
        guard !searchText.isEmpty else { return }
        let query = searchText.trimmingCharacters(in: .whitespaces)
        let words = query.lowercased().split(separator: " ").map(String.init)

        // Search saved places (instant, in-memory)
        placeSearchResults = places
            .filter { place in
                words.allSatisfy { word in
                    place.name.localizedCaseInsensitiveContains(word) ||
                    place.tags.contains { $0.localizedCaseInsensitiveContains(word) } ||
                    place.notes.localizedCaseInsensitiveContains(word)
                }
            }
            .sorted { a, b in
                let firstWord = words.first ?? query.lowercased()
                let aPrefix = a.name.lowercased().hasPrefix(firstWord)
                let bPrefix = b.name.lowercased().hasPrefix(firstWord)
                if aPrefix != bPrefix { return aPrefix }
                return a.name < b.name
            }

        // Transit stops and routes come from the bundled JSON (in memory).
        // Typing a search is an explicit request, so it may trigger the
        // one-off decode even when no transit layer is switched on.
        await transit.loadIfNeeded()
        guard isCurrent(query) else { return }
        transitSearchResults = Self.searchStops(transit.stops, query: query)
        routeSearchResults = Self.searchRoutes(transit.routes, query: query)

        // Search Apple Maps POIs (network call)
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.resultTypes = [.pointOfInterest, .address]
        if let userLocation {
            request.region = MKCoordinateRegion(
                center: userLocation,
                span: MKCoordinateSpan(latitudeDelta: 0.1, longitudeDelta: 0.1)
            )
        }
        let search = CancellableSearch(MKLocalSearch(request: request))
        let response = await withTaskCancellationHandler {
            try? await search.start()
        } onCancel: {
            search.cancel()
        }
        // A newer keystroke (or Cancel) superseded this query: drop its
        // results rather than flash stale POIs under the new text.
        guard isCurrent(query) else { return }
        searchResults = response?.mapItems ?? []
        showSearchResults = true
    }

    /// True while this task is live and `query` is still what's typed.
    private func isCurrent(_ query: String) -> Bool {
        !Task.isCancelled && searchText.trimmingCharacters(in: .whitespaces) == query
    }

    /// Looks up the place behind a type-ahead row when it is tapped: one
    /// `MKLocalSearch` for that row, not one per row as the list is shown.
    func resolve(_ completion: MKLocalSearchCompletion) async -> MKMapItem? {
        let search = CancellableSearch(MKLocalSearch(request: MKLocalSearch.Request(completion: completion)))
        let response = await withTaskCancellationHandler {
            try? await search.start()
        } onCancel: {
            search.cancel()
        }
        return response?.mapItems.first
    }

    // MARK: - Debounced Live Search

    /// Call on every keystroke — debounces 300ms then runs performSearch.
    func debouncedSearch(places: [Place], transit: TransitLayerStore, userLocation: CLLocationCoordinate2D?) {
        liveSearchTask?.cancel()
        let text = searchText
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else {
            showSearchResults = false
            isSearching = false
            completions = []
            completer.cancel()
            return
        }
        isSearching = true
        // The completer is made for a call per keystroke and throttles
        // itself, so it skips the debounce.
        lastLocation = userLocation
        completer.update(fragment: text.trimmingCharacters(in: .whitespaces), near: userLocation)
        liveSearchTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await performSearch(places: places, transit: transit, userLocation: userLocation)
            if !Task.isCancelled { isSearching = false }
        }
    }

    // MARK: - Transit matching (pure)

    /// Stops whose name contains every word, or whose plate code starts
    /// with the query; name-prefix matches first.
    nonisolated static func searchStops(_ stops: [TransitStop], query: String, limit: Int = 20) -> [TransitStop] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        let words = trimmed.lowercased().split(separator: " ").map(String.init)
        guard let first = words.first else { return [] }
        let matches = stops.filter { stop in
            if let code = stop.code, code.hasPrefix(trimmed) { return true }
            let name = stop.name.lowercased()
            return words.allSatisfy { name.contains($0) }
        }
        return Array(matches.sorted { a, b in
            let aCode = a.code == trimmed, bCode = b.code == trimmed
            if aCode != bCode { return aCode }
            let aPrefix = a.name.lowercased().hasPrefix(first)
            let bPrefix = b.name.lowercased().hasPrefix(first)
            if aPrefix != bPrefix { return aPrefix }
            return a.name < b.name
        }.prefix(limit))
    }

    /// Routes whose short name starts with the query, or whose long name
    /// contains every word; exact short-name matches first.
    nonisolated static func searchRoutes(_ routes: [TransitRoute], query: String, limit: Int = 10) -> [TransitRoute] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        let words = trimmed.lowercased().split(separator: " ").map(String.init)
        guard !words.isEmpty else { return [] }
        let matches = routes.filter { route in
            route.short.lowercased().hasPrefix(trimmed.lowercased())
                || words.allSatisfy { route.long.lowercased().contains($0) }
        }
        return Array(matches.sorted { a, b in
            let aExact = a.short.caseInsensitiveCompare(trimmed) == .orderedSame
            let bExact = b.short.caseInsensitiveCompare(trimmed) == .orderedSame
            if aExact != bExact { return aExact }
            return a.short.localizedStandardCompare(b.short) == .orderedAscending
        }.prefix(limit))
    }

    // MARK: - Clear

    func clearSearch() {
        liveSearchTask?.cancel()
        isSearching = false
        searchText = ""
        searchResults = []
        completions = []
        completer.cancel()
        placeSearchResults = []
        transitSearchResults = []
        routeSearchResults = []
        showSearchResults = false
    }
}

/// Lets the cancellation handler (a `@Sendable` closure) cancel the
/// in-flight `MKLocalSearch`. `cancel()` is safe to call from any thread.
private final class CancellableSearch: @unchecked Sendable {
    private let search: MKLocalSearch

    init(_ search: MKLocalSearch) { self.search = search }

    func start() async throws -> MKLocalSearch.Response { try await search.start() }

    func cancel() { search.cancel() }
}
