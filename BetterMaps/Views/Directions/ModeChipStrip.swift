import SwiftUI

/// "Walk 🕒3 › Luas Red 🕒13 › DART 🕒26": one coloured chip per leg, wrapping
/// onto further lines when the journey has many legs.
struct ModeChipStrip: View {
    let legs: [Leg]

    var body: some View {
        FlowLayout(spacing: 4) {
            ForEach(Array(legs.enumerated()), id: \.element.id) { index, leg in
                HStack(spacing: 4) {
                    if index > 0 {
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                    chip(for: leg)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(legs.map(DirectionsFormat.chipLabel).joined(separator: ", then "))
    }

    private func chip(for leg: Leg) -> some View {
        let color = TransitColors.leg(for: leg)
        return HStack(spacing: 3) {
            Image(systemName: leg.mode.systemImage)
                .font(.caption2.weight(.semibold))
            Text(DirectionsFormat.legName(leg))
                .font(.caption.weight(.semibold))
            // The clock separates the route number from the leg's minutes:
            // without it "Bus 39A 12" reads as one run of numbers.
            HStack(spacing: 1) {
                Image(systemName: "clock")
                    .font(.caption2.weight(.semibold))
                Text(DirectionsFormat.wholeMinutes(leg.durationSeconds))
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
            }
            .padding(.leading, 2)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .foregroundStyle(leg.mode == .walk ? AnyShapeStyle(.secondary) : AnyShapeStyle(color))
        .background(color.opacity(leg.mode == .walk ? 0.12 : 0.18), in: Capsule())
    }
}

/// The legs on one line for the swipeable route cards: a walk or cycle as its
/// icon and minutes, a ride as its icon and route ("🚶4 › 🚌82 › 🚌7A").
/// When even that does not fit, the walks go and only the rides show; when
/// the rides alone do not fit, the first ones and a count of the rest.
struct CompactLegStrip: View {
    let legs: [Leg]

    /// What to try, widest first: every leg, the rides alone, then the first
    /// three, two and one rides with a count of the rest. Built as a list
    /// rather than `if`s inside `ViewThatFits`, so no empty candidate can
    /// "fit" and win.
    private var candidates: [(shown: [Leg], more: Int)] {
        let rides = legs.filter(\.mode.isTransit)
        var result: [(shown: [Leg], more: Int)] = [(legs, 0)]
        if !rides.isEmpty, rides.count < legs.count { result.append((rides, 0)) }
        for kept in [3, 2, 1] where rides.count > kept {
            result.append((Array(rides.prefix(kept)), rides.count - kept))
        }
        return result
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            ForEach(Array(candidates.enumerated()), id: \.offset) { _, candidate in
                strip(candidate.shown, more: candidate.more)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(legs.map(DirectionsFormat.chipLabel).joined(separator: ", then "))
    }

    private func strip(_ shown: [Leg], more: Int = 0) -> some View {
        HStack(spacing: 4) {
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, leg in
                if index > 0 {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.tertiary)
                }
                chip(for: leg)
            }
            if more > 0 {
                Text("+\(more)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .fixedSize()
    }

    private func chip(for leg: Leg) -> some View {
        let color = TransitColors.leg(for: leg)
        let ride = leg.mode.isTransit
        let label = ride
            ? (leg.routeShortName.map(TransitArrivalsView.routeLabel) ?? leg.mode.displayName)
            : DirectionsFormat.wholeMinutes(leg.durationSeconds)
        return HStack(spacing: 3) {
            Image(systemName: leg.mode.systemImage)
                .font(.caption2.weight(.semibold))
            Text(label)
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .foregroundStyle(ride ? AnyShapeStyle(color) : AnyShapeStyle(.secondary))
        .background(color.opacity(ride ? 0.18 : 0.12), in: Capsule())
    }
}
