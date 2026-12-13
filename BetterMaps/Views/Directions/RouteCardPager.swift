import SwiftUI

/// The route options as cards side by side, one in view with the edge of the
/// next showing, and page dots under them. Swiping draws the card in view
/// on the map; tapping a card opens its steps. The sheet shows these at its
/// lower heights and the full list (`DirectionsSheet.itineraryList`) once
/// pulled up to full height.
struct RouteCardPager: View {
    let itineraries: [Itinerary]
    /// The option drawn on the map; the pager scrolls to it.
    let selectedId: Itinerary.ID?
    /// A re-plan is running: the cards dim and a spinner shows by the dots.
    var isUpdating = false
    /// A swipe brought this card into view.
    let onFocus: (Itinerary) -> Void
    /// A card was tapped.
    let onOpen: (Itinerary) -> Void

    @State private var pageId: Itinerary.ID?

    /// How much of the next card shows, so the row reads as swipeable.
    private static let nextCardPeek: CGFloat = 24
    private static let spacing: CGFloat = 8

    private var currentIndex: Int {
        pageId.flatMap { id in itineraries.firstIndex { $0.id == id } } ?? 0
    }

    var body: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: Self.spacing) {
                    ForEach(Array(itineraries.enumerated()), id: \.element.id) { index, itinerary in
                        ItineraryCard(itinerary: itinerary, index: index,
                                      isSelected: false, compact: true) {
                            onOpen(itinerary)
                        }
                        .containerRelativeFrame(.horizontal) { length, _ in
                            itineraries.count > 1 ? length - Self.nextCardPeek : length
                        }
                    }
                }
                // Measured once at the tallest card, then every card fills
                // that height: cards of different heights side by side
                // looked like a broken row.
                .fixedSize(horizontal: false, vertical: true)
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $pageId)
            // The cards' rounded edges and the next card's peek run into the
            // sheet's side margins instead of being cut at them.
            .scrollClipDisabled()
            .opacity(isUpdating ? 0.55 : 1)

            HStack(spacing: 8) {
                if itineraries.count > 1 {
                    PageDots(count: itineraries.count, current: currentIndex)
                }
                if isUpdating {
                    ProgressView()
                        .controlSize(.mini)
                        .accessibilityLabel("Updating")
                }
            }
            .frame(maxWidth: .infinity, minHeight: 10)
        }
        .onAppear {
            if let selectedId, itineraries.contains(where: { $0.id == selectedId }) { pageId = selectedId }
        }
        .onChange(of: pageId) { _, id in
            guard let id, id != selectedId, let itinerary = itineraries.first(where: { $0.id == id }) else { return }
            onFocus(itinerary)
        }
        .onChange(of: selectedId) { _, id in
            guard let id, id != pageId, itineraries.contains(where: { $0.id == id }) else { return }
            withAnimation { pageId = id }
        }
    }
}

/// "● ○ ○ ○": which card of how many is in view. Decorative: VoiceOver
/// reads the cards themselves.
private struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 7) {
            ForEach(0..<count, id: \.self) { index in
                Circle()
                    .fill(index == current ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                    .frame(width: 7, height: 7)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: current)
        .accessibilityHidden(true)
    }
}

/// Walk, Transit and Cycle as one bar of segments where any combination can
/// be on: Transit and Cycle together plan cycling to the first stop as well
/// as each on its own. The last segment on cannot be switched off.
struct TravelModePicker: View {
    let selected: Set<TravelSegment>
    let onToggle: (TravelSegment) -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(TravelSegment.allCases) { segment in
                let on = selected.contains(segment)
                Button {
                    onToggle(segment)
                } label: {
                    Image(systemName: segment.systemImage)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(on ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background {
                            if on {
                                Capsule()
                                    .fill(Color(.systemBackground))
                                    .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(segment.displayName)
                .accessibilityValue(on ? "On" : "Off")
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityHint(on && selected.count == 1 ? "At least one way to travel stays on" : "")
                .accessibilityIdentifier("directions.segment.\(segment.rawValue)")
            }
        }
        .padding(3)
        .background(Color(.tertiarySystemFill), in: Capsule())
        .sensoryFeedback(.selection, trigger: selected)
        .animation(.easeInOut(duration: 0.15), value: selected)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Travel by")
    }
}
