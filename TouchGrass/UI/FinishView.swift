import SwiftUI

/// The finish screen for each outcome (section 7.7).
///
/// A Completed Walk that made its date a Walked day shows what it brought: the Plant, Growth +1, any new Growth Stage,
/// the new Streak, and any Streak Freeze earned, not kept, or returned (M4-T7). A Completed Walk on a date that was
/// already a Walked day says it is a bonus and shows no progress (`WALK-13`).
struct FinishView: View {
    let finished: FinishedWalk
    /// What the Walk's new Walked day brought; `nil` for an Unfinished Walk or a bonus Walk.
    let moment: WalkedDayMoment?
    let today: LocalDate
    let plantName: String?
    let goHome: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    @ScaledMetric(relativeTo: .largeTitle) private var plantSize: CGFloat = 170

    var body: some View {
        ActionScreen {
            VStack(spacing: 20) {
                header
                    .padding(.top, 40)

                Text(title)
                    .font(Theme.titleFont)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("finish.title")

                VStack(spacing: 10) {
                    ForEach(lines, id: \.self) { line in
                        Text(line)
                            .font(.body)
                            .foregroundStyle(Theme.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                }
                .accessibilityIdentifier("finish.lines")

                if let moment {
                    momentLines(moment)
                }

                VStack(spacing: 12) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) { statTiles }
                        VStack(spacing: 12) { statTiles }
                    }
                    if let moment {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 12) { progressTiles(moment) }
                            VStack(spacing: 12) { progressTiles(moment) }
                        }
                    }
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

    /// The Plant after this Walked day, growing into view; with Reduce Motion on it only fades in (`A11Y-04`).
    @ViewBuilder
    private var header: some View {
        if let moment {
            let look = PlantLook(stage: moment.stage, isWilting: false, season: PlantSeason(month: today.month, hemisphere: .current))
            PlantArtwork(look: look, name: plantName, size: min(plantSize, 240))
                .scaleEffect(appeared || reduceMotion ? 1 : 0.6, anchor: .bottom)
                .opacity(appeared ? 1 : 0)
                .animation(reduceMotion ? .easeIn(duration: 0.3) : .spring(response: 0.6, dampingFraction: 0.6), value: appeared)
                .accessibilityIdentifier("finish.plant")
        } else {
            Image(systemName: symbol)
                .font(.system(size: 54, weight: .semibold))
                .foregroundStyle(isCompleted ? Theme.grass : Theme.secondaryText)
                .frame(width: 112, height: 112)
                .background((isCompleted ? Theme.grass : Color.secondary).opacity(0.12), in: Circle())
                .symbolEffect(.bounce, value: appeared && isCompleted && !reduceMotion)
                .accessibilityHidden(true)
                .padding(.top, 8)
        }
    }

    /// A new Growth Stage and any Streak Freeze earned, not kept, or returned, each beside its own symbol.
    @ViewBuilder
    private func momentLines(_ moment: WalkedDayMoment) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let stage = moment.newStage {
                momentLine(L10n.Finish.newStage(stage, name: plantName), systemImage: "leaf.fill", tint: Theme.grass, identifier: "finish.newStage")
            }
            if let earned = moment.earnedFreeze {
                momentLine(L10n.Finish.freezeEarned(earned, streak: moment.streak), systemImage: "snowflake", tint: Theme.frost, identifier: "finish.freezeEarned")
            }
            if let returned = moment.returnedFreeze {
                momentLine(L10n.Finish.freezeReturned(returned), systemImage: "snowflake", tint: Theme.frost, identifier: "finish.freezeReturned")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func momentLine(_ text: String, systemImage: String, tint: Color, identifier: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: systemImage)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(text)
                .font(.body.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }

    /// Growth +1 and the new Streak (section 7.7).
    @ViewBuilder
    private func progressTiles(_ moment: WalkedDayMoment) -> some View {
        StatTile(label: L10n.Finish.growth, text: "+\((moment.growth - moment.growthBefore).formatted())", identifier: "finish.growth")
        StatTile(label: L10n.Finish.streak, value: moment.streak, identifier: "finish.streak")
    }

    @ViewBuilder
    private var statTiles: some View {
        StatTile(
            label: finished.isHonourWalk ? L10n.Finish.honourMinutes : L10n.Finish.walkingMinutes,
            value: walkingMinutes,
            identifier: "finish.walkingMinutes"
        )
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
            if moment != nil {
                lines.append(L10n.Finish.completedBody(honour: finished.isHonourWalk))
            } else {
                lines.append(L10n.Finish.bonus(date: finished.startDate ?? today, today: today))
            }
        case .unfinishedShortOfWalking:
            lines.append(L10n.Finish.shortBody(minutes: walkingMinutes, honour: finished.isHonourWalk))
            if finished.sightingCount > 0 {
                lines.append(L10n.Finish.sightingsKept(finished.sightingCount))
            }
        case .unfinishedWithoutSighting:
            lines.append(L10n.Finish.noSightingBody(honour: finished.isHonourWalk))
        }
        switch finished.endReason {
        case .noWalkingMotion: lines.append(L10n.Finish.autoEnded(at: finished.endTime))
        case .timeLimit: lines.append(L10n.Finish.timeLimitEnded(at: finished.endTime))
        case .finished: break
        }
        return lines
    }
}
