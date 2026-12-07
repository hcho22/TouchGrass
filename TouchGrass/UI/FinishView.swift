import SwiftUI

/// The finish screen, functional version, for each outcome (section 7.7).
struct FinishView: View {
    let finished: FinishedWalk
    let goHome: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        ActionScreen {
            VStack(spacing: 20) {
                Image(systemName: symbol)
                    .font(.system(size: 54, weight: .semibold))
                    .foregroundStyle(isCompleted ? Theme.grass : .secondary)
                    .frame(width: 112, height: 112)
                    .background((isCompleted ? Theme.grass : Color.secondary).opacity(0.12), in: Circle())
                    .symbolEffect(.bounce, value: appeared && isCompleted && !reduceMotion)
                    .accessibilityHidden(true)
                    .padding(.top, 48)

                Text(title)
                    .font(Theme.titleFont)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("finish.title")

                VStack(spacing: 10) {
                    ForEach(lines, id: \.self) { line in
                        Text(line)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .accessibilityIdentifier("finish.lines")

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { statTiles }
                    VStack(spacing: 12) { statTiles }
                }
                .padding(.top, 8)
            }
            .padding(.horizontal, 24)
        } actions: {
            Button(L10n.Finish.home, action: goHome)
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("finish.home")
        }
        .sensoryFeedback(.success, trigger: appeared) { _, shown in shown && isCompleted }
        .onAppear { appeared = true }
    }

    @ViewBuilder
    private var statTiles: some View {
        StatTile(label: L10n.Finish.walkingMinutes, value: walkingMinutes, identifier: "finish.walkingMinutes")
        StatTile(label: L10n.Finish.sightings, value: finished.sightingCount, identifier: "finish.sightings")
    }

    private var isCompleted: Bool { finished.result == .completed }

    private var walkingMinutes: Int {
        WalkProgress(walkingSeconds: finished.walkingSeconds, sightingCount: finished.sightingCount).walkingMinutes
    }

    private var symbol: String {
        switch finished.result {
        case .completed: "checkmark.seal.fill"
        case .unfinishedShortOfWalking: "figure.walk"
        case .unfinishedWithoutSighting: "camera.viewfinder"
        }
    }

    private var title: String {
        switch finished.result {
        case .completed: L10n.Finish.completedTitle
        case .unfinishedShortOfWalking: L10n.Finish.shortTitle
        case .unfinishedWithoutSighting: L10n.Finish.noSightingTitle
        }
    }

    private var lines: [String] {
        var lines: [String] = []
        switch finished.result {
        case .completed:
            lines.append(L10n.Finish.completedBody)
        case .unfinishedShortOfWalking:
            lines.append(L10n.Finish.shortBody(minutes: walkingMinutes))
            if finished.sightingCount > 0 {
                lines.append(L10n.Finish.sightingsKept(finished.sightingCount))
            }
        case .unfinishedWithoutSighting:
            lines.append(L10n.Finish.noSightingBody)
        }
        if finished.endReason == .noWalkingMotion {
            lines.append(L10n.Finish.autoEnded(at: finished.endTime))
        }
        return lines
    }
}

private struct StatTile: View {
    let label: String
    let value: Int
    let identifier: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value, format: .number)
                .font(.system(.title, design: .rounded, weight: .bold))
                .monospacedDigit()
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .padding(.horizontal, 8)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }
}
