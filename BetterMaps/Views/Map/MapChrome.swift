import SwiftUI
import MapKit

/// Floating map chrome: the round Layers button top-left (with the
/// trail-draft resume chip under it) and the compass top-right. On iPhone and
/// iPad the locate button rides on the bottom sheet's top edge instead
/// (`MapLocateButton`, placed by `MapScreen`), so it slides up and down with
/// the sheet as in Apple Maps (Gabe, 2026-12-13); the Mac, which has no
/// sliding sheet, keeps it here under the Layers row. The chrome fades out
/// while the sheet is expanded and covers it. No text floats over
/// the map: everything here is a control. The route / directions chip is not
/// here: it sits just above the search sheet (`MapScreen.bottomRouteChip`).
struct MapChrome: View {
    let mapScope: Namespace.ID
    let isHidden: Bool
    let isLayersOpen: Bool
    let onToggleLayers: () -> Void
    /// Shown while a kept trail draft exists.
    var draftChip: DraftResumeChip? = nil
    /// Location access granted: the system location button can centre the
    /// map. Otherwise a plain button asks for access first.
    var canLocateUser: Bool = true
    var onRequestLocation: () -> Void = {}
    /// False where the locate button rides on the sheet instead.
    var showsLocateButton: Bool = true

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                LayersButton(isOpen: isLayersOpen, action: onToggleLayers)
                if let draftChip, !isLayersOpen {
                    draftChip
                        .transition(.opacity)
                }
            }
            Spacer(minLength: 0)
            controls
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .opacity(isHidden ? 0 : 1)
        .allowsHitTesting(!isHidden)
        .accessibilityHidden(isHidden)
        .animation(.easeInOut(duration: 0.2), value: isHidden)
    }

    private var controls: some View {
        VStack(spacing: 10) {
            if showsLocateButton {
                MapLocateButton(mapScope: mapScope, canLocateUser: canLocateUser,
                                onRequestLocation: onRequestLocation)
            }

            MapCompass(scope: mapScope)
                .mapControlVisibility(.automatic)
        }
    }
}

/// The locate button on its rounded material tile. With location access it
/// is the system button (centre, then follow with heading); before access a
/// plain button asks for it on this first tap, not at launch.
struct MapLocateButton: View {
    let mapScope: Namespace.ID
    var canLocateUser: Bool = true
    var onRequestLocation: () -> Void = {}

    var body: some View {
        button
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
            .shadow(color: .black.opacity(0.12), radius: 4, y: 1)
    }

    @ViewBuilder
    private var button: some View {
        if canLocateUser {
            MapUserLocationButton(scope: mapScope)
                .frame(width: 44, height: 44)
                .tint(.accentColor)
        } else {
            // Location is asked for on this first tap, not at launch.
            Button(action: onRequestLocation) {
                Image(systemName: "location")
                    .font(.body)
                    .foregroundStyle(.tint)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Show my location")
        }
    }
}
