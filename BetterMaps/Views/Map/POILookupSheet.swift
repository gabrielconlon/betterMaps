import SwiftUI
import MapKit

/// Opened the moment the user taps the map away from any pin, stop or trail:
/// shows a loading line while the nearest place is looked up, then the place
/// (`POIAddToLayerView`) or an empty state. Nothing floats over the map.
struct POILookupSheet: View {
    let coordinate: CLLocationCoordinate2D
    /// Set when the tap landed on one of Apple's labelled places: that place
    /// is looked up, not the nearest one to `coordinate`.
    var feature: MapFeature? = nil
    let onDismiss: () -> Void
    var onDirections: (DirectionsEndpoint) -> Void = { _ in }
    var onOpenStop: (TransitStop) -> Void = { _ in }

    private enum Phase {
        case loading
        case found(MKMapItem)
        case nothing
    }

    @State private var phase: Phase = .loading

    var body: some View {
        Group {
            switch phase {
            case .loading:
                StatusView(status: .loading("Finding place…"))
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .accessibilityAddTraits(.updatesFrequently)
            case .found(let item):
                POIAddToLayerView(mapItem: item, onDismiss: onDismiss,
                                  onDirections: onDirections, onOpenStop: onOpenStop)
            case .nothing:
                StatusView(status: .empty(title: "Nothing here",
                                          hint: "Long-press to save a spot.",
                                          systemImage: "mappin.slash",
                                          action: nil))
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .task {
            let item: MKMapItem?
            if let feature {
                item = await POILookup.item(for: feature)
            } else {
                item = await POILookup.nearestItem(to: coordinate)
            }
            guard !Task.isCancelled else { return }
            phase = item.map(Phase.found) ?? .nothing
        }
    }
}
