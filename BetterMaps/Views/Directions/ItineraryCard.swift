import SwiftUI

/// One route option: the duration first (what people compare on), when the
/// first ride leaves and when it arrives, the walk/changes summary, then the
/// leg chips. Shared by the swipeable cards and the full-height list; a tap
/// opens the option's steps, which the trailing Steps mark says.
struct ItineraryCard: View {
    let itinerary: Itinerary
    /// Position in the list, for the accessibility identifier.
    let index: Int
    let isSelected: Bool
    /// Accessibility identifier stem; the index is appended.
    var identifierPrefix = "directions.itinerary"
    /// The swipeable cards' size: when on one line, the legs on one line
    /// (route numbers only, walks dropped first if they do not fit). Cards
    /// that wrapped their legs over three lines did not fit at half height.
    var compact = false
    let onSelect: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(DirectionsFormat.minutes(itinerary.durationSeconds))
                            .font(.title2.weight(.bold))
                            .monospacedDigit()
                        if compact {
                            // No route name here: the chips below name it, and
                            // beside the Steps mark it cut off the arrival.
                            // At accessibility sizes the two go on lines of
                            // their own.
                            Group {
                                if dynamicTypeSize.isAccessibilitySize {
                                    Text(DirectionsFormat.leavesLine(itinerary))
                                    Text(DirectionsFormat.arrivalLine(itinerary))
                                } else {
                                    Text(DirectionsFormat.leavesLine(itinerary) + " · "
                                         + DirectionsFormat.arrivalLine(itinerary).lowercased())
                                        .lineLimit(2)
                                }
                            }
                            .font(.subheadline)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        } else {
                            Text(DirectionsFormat.departureLine(itinerary))
                                .font(.subheadline)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Text(DirectionsFormat.arrivalLine(itinerary))
                                .font(.subheadline)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 8)
                    StepsMark(compact: compact)
                }
                HStack(spacing: 6) {
                    Text(DirectionsFormat.summary(walkSeconds: itinerary.walkSeconds,
                                                  bikeSeconds: itinerary.bikeSeconds,
                                                  transfers: itinerary.transfers))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if let reason = itinerary.reason, !reason.isEmpty {
                        ReasonChip(reason: reason)
                    }
                    if itinerary.legs.contains(where: \.isRealtime) {
                        LiveBadge()
                    }
                }
                if compact {
                    CompactLegStrip(legs: itinerary.legs)
                } else {
                    ModeChipStrip(legs: itinerary.legs)
                }
            }
            .padding(12)
            // Fills the height it is given, so cards side by side in the
            // pager are all as tall as the tallest; in the list it is
            // offered no height and keeps its own.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 2)
            }
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("\(identifierPrefix).\(index)")
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint("Shows this journey's steps")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// "48 minutes, leaves 10:05, arrives 10:53, walk 9 min · 1 change, via Luas Red, DART."
    private var accessibilityLabel: String {
        let modes = itinerary.transitLegs.map(DirectionsFormat.legName)
        var sentence = "\(DirectionsFormat.minutes(itinerary.durationSeconds).replacingOccurrences(of: " min", with: " minutes"))"
        sentence += ", leaves \(DirectionsFormat.clock(itinerary.start)), arrives \(DirectionsFormat.clock(itinerary.end))"
        sentence += ", \(DirectionsFormat.summary(walkSeconds: itinerary.walkSeconds, bikeSeconds: itinerary.bikeSeconds, transfers: itinerary.transfers))"
        if !modes.isEmpty { sentence += ", via \(modes.joined(separator: ", "))" }
        if let reason = itinerary.reason, !reason.isEmpty { sentence += ", \(reason.lowercased())" }
        return sentence + "."
    }
}

/// Why ranking placed an option where it did: "Rail" in the accent colour,
/// anything else ("Fastest by Bus", "Quiet roads") in the quieter secondary tint.
struct ReasonChip: View {
    let reason: String

    private var isRail: Bool { reason == RankingRules.railReason }

    var body: some View {
        Text(reason)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(isRail ? Color.accentColor.opacity(0.12) : Color(.tertiarySystemFill), in: Capsule())
            .foregroundStyle(isRail ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            .accessibilityIdentifier("directions.reason.\(reason)")
    }
}

/// The card's "Steps" mark: says what a tap does. Part of the card's
/// button, not a button of its own.
private struct StepsMark: View {
    var compact = false

    var body: some View {
        Group {
            if compact {
                HStack(spacing: 3) {
                    Text("Steps")
                    Image(systemName: "chevron.forward.2")
                }
                .font(.caption.weight(.semibold))
            } else {
                VStack(spacing: 2) {
                    Image(systemName: "chevron.forward.2")
                        .font(.body.weight(.semibold))
                    Text("Steps")
                        .font(.caption.weight(.semibold))
                }
            }
        }
        .foregroundStyle(.tint)
        .padding(.horizontal, compact ? 8 : 10)
        .padding(.vertical, compact ? 5 : 8)
        .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityHidden(true)
    }
}

/// Green "Live" pill, as on the arrivals board.
struct LiveBadge: View {
    var body: some View {
        Text("Live")
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.green.opacity(0.18))
            .foregroundStyle(Color.green)
            .clipShape(Capsule())
    }
}
