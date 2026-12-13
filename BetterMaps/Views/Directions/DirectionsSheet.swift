import SwiftUI
import SwiftData
import CoreLocation

/// The directions sheet: from / to, how to travel (Walk, Transit, Cycle, any
/// combination), when, the travel options (folded), then the journeys found.
/// Below full height the journeys are cards to swipe through, each drawn on
/// the map as it comes into view; at full height they are a list. Tapping
/// one swaps the journeys for its steps. Everything lives in this one sheet:
/// the endpoint picker replaces the content rather than stacking another
/// sheet.
struct DirectionsSheet: View {
    let model: DirectionsViewModel
    /// An option was picked: the host drops the sheet so the map shows it.
    let onSelectItinerary: () -> Void
    /// Fallback when planning fails or finds nothing.
    let onOpenInAppleMaps: (_ name: String, _ coordinate: CLLocationCoordinate2D) -> Void
    /// The endpoint picker opened: the host raises the sheet for the keyboard.
    var onEditEndpoints: () -> Void = {}
    /// The sheet is at full height (always, on the Mac): the journeys show
    /// as a list rather than as cards to swipe.
    var isExpanded = false

    @Environment(\.dismiss) private var dismiss
    @State private var editing: DirectionsEndpointPicker.Which?
    @State private var showsOptions = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let editing {
                    DirectionsEndpointPicker(
                        which: editing,
                        userLocation: model.userLocation,
                        onPick: { endpoint in
                            if editing == .origin { model.setOrigin(endpoint) } else { model.setDestination(endpoint) }
                            self.editing = nil
                        },
                        onCancel: { self.editing = nil }
                    )
                } else {
                    header
                    if model.showsSteps, let selected = model.selectedItinerary {
                        selectedView(selected)
                    } else {
                        TravelModePicker(selected: model.segments, onToggle: model.toggle(_:))
                        planningView
                    }
                    DirectionsAttributionFooter()
                }
            }
            .padding(.horizontal)
            // Clears the system drag indicator, the sheet's only grabber.
            .padding(.top, 20)
            .padding(.bottom)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(spacing: 6) {
                endpointButton(.origin, model.origin, placeholder: "Choose a starting point",
                               icon: "circle", color: .blue)
                endpointButton(.destination, model.destination, placeholder: "Choose a destination",
                               icon: "mappin.circle.fill", color: .red)
            }
            Button(action: model.swapEndpoints) {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.tint)
            .accessibilityLabel("Swap start and destination")
            .disabled(model.origin == nil && model.destination == nil)

            Button(action: { dismiss() }) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close directions")
            .accessibilityIdentifier("directions.close")
        }
    }

    private func endpointButton(_ which: DirectionsEndpointPicker.Which, _ endpoint: DirectionsEndpoint?,
                                placeholder: String, icon: String, color: Color) -> some View {
        Button {
            editing = which
            onEditEndpoints()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.callout)
                    .foregroundStyle(color)
                    .frame(width: 20)
                    .accessibilityHidden(true)
                Text(endpoint?.name ?? placeholder)
                    .font(.subheadline.weight(endpoint == nil ? .regular : .semibold))
                    .foregroundStyle(endpoint == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(height: 40)
            .frame(maxWidth: .infinity)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(which.title): \(endpoint?.name ?? "not set")")
        .accessibilityHint("Changes the \(which == .origin ? "starting point" : "destination")")
        .accessibilityIdentifier(which == .origin ? "directions.origin" : "directions.destination")
    }

    // MARK: - Planning

    @ViewBuilder
    private var planningView: some View {
        // Below full height the cards come straight under the mode bar, so
        // they fit at half height; when and how follow them. At full height
        // there is room for both, and the list reads best under its settings.
        if isExpanded {
            whenAndHow
            results
            rainLine
        } else {
            results
            rainLine
            whenAndHow
        }
    }

    /// Leave now / at a time, and the folded travel options.
    @ViewBuilder
    private var whenAndHow: some View {
        DirectionsTimeControls(departNow: model.departNow, time: model.time, arriveBy: model.arriveBy,
                               onSetDepartNow: model.setDepartNow(_:),
                               onSetTime: model.setTime(_:),
                               onSetArriveBy: model.setArriveBy(_:))

        DisclosureGroup(isExpanded: $showsOptions) {
            VStack(alignment: .leading, spacing: 4) {
                // Cycling on or off is the mode picker's Cycle segment.
                DirectionsTripControls(prefs: model.prefs, onChange: model.apply(_:), showsCycleToggle: false)
            }
            .padding(.top, 4)
        } label: {
            HStack(spacing: 6) {
                Text("Options")
                    .font(.subheadline.weight(.semibold))
                Text(optionsSummary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(minHeight: 32)
        }
        .tint(.primary)
        .accessibilityIdentifier("directions.options")
    }

    /// One quiet line under the results, never a banner: what the forecast
    /// says and, when the walks were shortened for it, a way back.
    @ViewBuilder
    private var rainLine: some View {
        if let hint = model.rainHint {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "cloud.rain")
                    .accessibilityHidden(true)
                Text(rainText(hint))
                if model.rainAdjusted {
                    Button("Undo") { model.undoRainAdjustment() }
                        .buttonStyle(.plain)
                        .foregroundStyle(.tint)
                        .accessibilityIdentifier("directions.rainUndo")
                        .accessibilityHint("Plans again with your own walking limit")
                }
                Spacer(minLength: 0)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(minHeight: 32)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("directions.rainHint")
        }
    }

    /// "Rain likely around 17:00 near Blanchardstown. Showing shorter walks."
    private func rainText(_ hint: RainHint) -> String {
        var text = "Rain likely around \(DirectionsFormat.clock(hint.hour)) near \(hint.nearName)."
        if model.rainAdjusted { text += " Showing shorter walks." }
        return text
    }

    /// "Walk up to 10 min · Bus, Luas, DART, Rail"
    private var optionsSummary: String {
        let modes = DirectionsControlsOrder.modes.filter { model.prefs.enabledModes.contains($0) }
        let modeText = modes.isEmpty ? "no transit" : modes.map(\.displayName).joined(separator: ", ")
        return "\(model.prefs.walkToleranceLabel) · \(modeText)"
    }

    @ViewBuilder
    private var results: some View {
        switch model.phase {
        case .idle:
            if model.origin == nil {
                StatusView(status: .empty(title: "Where are you starting from?",
                                          hint: "Location is unknown, so pick a starting point above.",
                                          systemImage: "location.slash",
                                          action: (label: "Choose a start", id: "origin"))) { _ in
                    editing = .origin
                    onEditEndpoints()
                }
            } else {
                StatusView(status: .empty(title: "Choose a destination", hint: nil,
                                          systemImage: "mappin.slash", action: nil))
            }

        case .loading:
            if model.itineraries.isEmpty {
                SkeletonRows(count: 2)
                    .accessibilityLabel("Finding journeys")
            } else if isExpanded {
                VStack(alignment: .leading, spacing: 8) {
                    StatusView(status: .loading("Updating…"))
                    journeys.opacity(0.55)
                }
            } else {
                // No line of its own above the cards: at half height it
                // pushed them out of view. The pager shows a spinner by its dots.
                journeys
            }

        case .results:
            VStack(spacing: 8) {
                lateWarnings
                journeys
            }

        case .empty(let suggestRelaxWalk, let suggestTransfers):
            VStack(spacing: 8) {
                lateWarnings
                StatusView(status: .empty(title: "No journeys found",
                                          hint: emptyHint(suggestRelaxWalk: suggestRelaxWalk,
                                                          suggestTransfers: suggestTransfers),
                                          systemImage: "tram", action: nil))
                HStack(spacing: 8) {
                    if suggestRelaxWalk {
                        Button("Walk any distance") { model.relaxWalkingLimit() }
                            .buttonStyle(.bordered)
                    }
                    if suggestTransfers {
                        Button("Allow changes") { model.allowTransfers() }
                            .buttonStyle(.bordered)
                    }
                }
                .controlSize(.small)
                .frame(minHeight: suggestRelaxWalk || suggestTransfers ? 44 : 0)
                appleMapsButton
            }
            .accessibilityIdentifier("directions.empty")

        case .unreachable(let message):
            VStack(spacing: 8) {
                StatusView(status: .failed(message: message, retryId: "retry")) { _ in
                    model.scheduleQuery(immediate: true)
                }
                appleMapsButton
            }
            .accessibilityIdentifier("directions.unreachable")
        }
    }

    private func emptyHint(suggestRelaxWalk: Bool, suggestTransfers: Bool) -> String {
        switch (suggestRelaxWalk, suggestTransfers) {
        case (true, true): return "Try walking further or allowing a change."
        case (true, false): return "Try walking a little further."
        case (false, true): return "Try allowing a change."
        case (false, false): return "Try another time or a nearby destination."
        }
    }

    /// Cards to swipe below full height, a list at full height.
    @ViewBuilder
    private var journeys: some View {
        Group {
            if isExpanded {
                itineraryList
            } else {
                RouteCardPager(itineraries: model.itineraries, selectedId: model.selectedId,
                               isUpdating: model.phase == .loading,
                               onFocus: { model.select($0) },
                               onOpen: openSteps)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("directions.results")
    }

    /// Every journey, the one drawn on the map outlined.
    private var itineraryList: some View {
        VStack(spacing: 8) {
            ForEach(Array(model.itineraries.enumerated()), id: \.element.id) { index, itinerary in
                ItineraryCard(itinerary: itinerary, index: index,
                              isSelected: itinerary.id == model.selectedId) {
                    openSteps(itinerary)
                }
            }
        }
    }

    private func openSteps(_ itinerary: Itinerary) {
        model.openSteps(itinerary)
        onSelectItinerary()
    }

    /// Arriving by a time: one warning per network that cannot make it, with
    /// its closest service right under it. Above the list on purpose: the
    /// network the user expected is missing from it, and the reason should
    /// be the first thing they read, not something to scroll for.
    @ViewBuilder
    private var lateWarnings: some View {
        if !model.lateOptions.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(model.lateOptions.enumerated()), id: \.element.itinerary.id) { index, late in
                    Label {
                        Text(lateText(late))
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("directions.lateWarning.\(index)")
                    ItineraryCard(itinerary: late.itinerary, index: index,
                                  isSelected: late.itinerary.id == model.selectedId,
                                  identifierPrefix: "directions.late") {
                        openSteps(late.itinerary)
                    }
                }
            }
            .padding(.bottom, 4)
        }
    }

    /// "No DART gets you there by 09:15. The closest arrives at 09:25."
    private func lateText(_ late: DirectionsViewModel.LateOption) -> String {
        "No \(late.mode.displayName) gets you there by \(DirectionsFormat.clock(late.target)). "
            + "The closest arrives at \(DirectionsFormat.clock(late.itinerary.end))."
    }

    @ViewBuilder
    private var appleMapsButton: some View {
        if let destination = model.destination {
            Button {
                onOpenInAppleMaps(destination.name, destination.coordinate)
            } label: {
                Label("Open in Apple Maps", systemImage: "arrow.triangle.turn.up.right.diamond")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
            .buttonStyle(.borderless)
        }
    }

    // MARK: - Selected option

    @ViewBuilder
    private func selectedView(_ itinerary: Itinerary) -> some View {
        Button {
            model.closeSteps()
        } label: {
            Label("All journeys", systemImage: "chevron.left")
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.tint)
        .accessibilityIdentifier("directions.back")

        HStack(alignment: .firstTextBaseline) {
            Text(DirectionsFormat.minutes(itinerary.durationSeconds))
                .font(.title2.weight(.bold))
                .monospacedDigit()
            Spacer(minLength: 8)
            Text(DirectionsFormat.timeRange(itinerary.start, itinerary.end))
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        Text(DirectionsFormat.summary(walkSeconds: itinerary.walkSeconds, bikeSeconds: itinerary.bikeSeconds,
                                      transfers: itinerary.transfers))
            .font(.subheadline)
            .foregroundStyle(.secondary)
        ModeChipStrip(legs: itinerary.legs)

        Divider()

        ItineraryTimeline(itinerary: itinerary, onShowOnMap: { dismiss() })
            .accessibilityIdentifier("directions.timeline")
    }
}

/// The order networks are listed in, shared by the controls and summaries.
enum DirectionsControlsOrder {
    static let modes: [TransitMode] = [.bus, .luas, .dart, .rail]
}
