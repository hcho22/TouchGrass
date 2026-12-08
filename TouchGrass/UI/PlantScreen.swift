import SwiftUI

/// The Plant screen: the Plant large with its name and Growth Stage, its Growth and the way to the next Growth Stage,
/// Wilting and how to revive it, the Streak, the Longest Streak, held Streak Freezes, and covering dates ahead
/// (`PLANT-10`, sections 7.9 and 7.10).
///
/// The Longest Streak is shown as a plain fact beside the Streak, never as a goal (`STRK-06`, `OQ-33`).
struct PlantScreen: View {
    let controller: WalkController

    @State private var question: FreezeQuestion?
    @State private var changes = 0
    @ScaledMetric(relativeTo: .largeTitle) private var plantSize: CGFloat = 250

    var body: some View {
        // The current date moves on at midnight while the screen stays open (`DAY-05`).
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            content(controller.walkerProgress())
        }
        .navigationTitle(L10n.Plant.title)
        .navigationBarTitleDisplayMode(.inline)
        .freezeConfirmation($question, held: controller.walkerProgress().heldStreakFreezes) { asked in
            switch asked {
            case .spend(let date, _):
                if (try? controller.spendStreakFreeze(on: date)) != nil { changes += 1 }
            case .takeBack(let date):
                if (try? controller.takeBackStreakFreeze(on: date)) != nil { changes += 1 }
            }
        }
        .sensoryFeedback(.success, trigger: changes)
    }

    private func content(_ progress: WalkerProgress) -> some View {
        let look = PlantLook(progress: progress, hemisphere: .current)
        let name = controller.plantName()
        return ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 10) {
                    PlantArtwork(look: look, name: name, size: min(plantSize, 320))
                    Text(L10n.Plant.name(name))
                        .font(Theme.titleFont)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("plant.name")
                    Text(L10n.Plant.stageLabel(look.stage))
                        .font(.title3)
                        .foregroundStyle(Theme.secondaryText)
                        .accessibilityIdentifier("plant.stage")
                }
                if look.isWilting {
                    wilting(name: name)
                }
                growthCard(progress, look: look)
                TileRow {
                    ProgressTile.number(progress.streak, label: L10n.Plant.streak, identifier: "plant.streak")
                    ProgressTile.number(progress.longestStreak, label: L10n.Plant.longestStreak, identifier: "plant.longestStreak")
                    ProgressTile.freezes(progress.heldStreakFreezes, identifier: "plant.freezes")
                }
                CoverAheadSection(progress: progress) { question = $0 }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .accessibilityIdentifier("plant.screen")
    }

    /// The Growth Stage the Plant grows into next: a seed becomes a sprout, and the ancient tree has none after it.
    private func nextStage(after stage: GrowthStage?) -> GrowthStage? {
        guard let stage else { return .sprout }
        return stage.next
    }

    /// Wilting, with a line about how to revive it (`PLANT-06`, section 7.9).
    private func wilting(name: String?) -> some View {
        VStack(spacing: 10) {
            WiltingBadge()
            Text(L10n.Plant.wiltingBody(name: name))
                .font(.body)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("plant.wilting.body")
        }
    }

    /// Growth and the way to the next Growth Stage, or, after the ancient tree stage, the Growth count and the
    /// seasonal look (`PLANT-05`, `PLANT-10`, section 7.9).
    private func growthCard(_ progress: WalkerProgress, look: PlantLook) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(L10n.Plant.growth)
                    .font(.headline)
                Spacer(minLength: 8)
                Text(progress.growth, format: .number)
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("plant.growth")
            if let next = nextStage(after: look.stage), let more = GrowthRules.growthToNextStage(from: progress.growth) {
                ProgressView(value: GrowthRules.fractionToNextStage(from: progress.growth) ?? 0)
                    .tint(Theme.grass)
                    .accessibilityHidden(true)
                FlowRow {
                    Text(L10n.Plant.next(next))
                        .font(.subheadline.weight(.semibold))
                    Text(L10n.Plant.moreGrowth(more))
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryText)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("plant.next")
                if look.stage == nil {
                    Text(L10n.Plant.seedBody)
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                if let season = look.season {
                    Label(L10n.Plant.seasonalLook(season), systemImage: season.symbol)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.grass)
                        .accessibilityIdentifier("plant.season")
                }
                Text(L10n.Plant.ancientBody)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// Covering the current date or one of the next 6 with a Streak Freeze, and taking one back before its date begins
/// (`FRZ-06`, section 7.10).
private struct CoverAheadSection: View {
    let progress: WalkerProgress
    let ask: (FreezeQuestion) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var dates: [LocalDate] {
        (0...StreakFreezeRules.advanceDays).map { progress.today.adding(days: $0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.Plant.aheadHeader)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if progress.heldStreakFreezes == 0, !dates.contains(where: { progress.coveredDates[$0] != nil }) {
                Text(L10n.Plant.aheadNone)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("plant.ahead.none")
            } else {
                VStack(spacing: 0) {
                    ForEach(dates, id: \.self) { date in
                        row(date)
                        if date != dates.last { Divider() }
                    }
                }
                .padding(.horizontal, 16)
                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                Text(L10n.Plant.aheadFooter)
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("plant.ahead")
    }

    private func row(_ date: LocalDate) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.Journal.dayTitle(date))
                    .font(.body.weight(.semibold))
                if date == progress.today {
                    Text(L10n.Journal.today)
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing(date)
        }
        .padding(.vertical, 10)
        .frame(minHeight: 56)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("plant.ahead.\(date)")
    }

    @ViewBuilder
    private func trailing(_ date: LocalDate) -> some View {
        if progress.walkedDays.contains(date) {
            Label(L10n.Journal.walkedDay, systemImage: "checkmark.seal.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.grass)
                .fixedSize()
        } else if progress.coveredDates[date] != nil {
            HStack(spacing: 10) {
                Label(L10n.Plant.covered, systemImage: "snowflake")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.frost)
                    .fixedSize()
                if progress.spendToTakeBack(on: date) != nil {
                    Button(L10n.Plant.takeBack) { ask(.takeBack(date)) }
                        .buttonStyle(CompactButtonStyle())
                        .fixedSize()
                        .accessibilityLabel(L10n.Plant.takeBackAccessibility(date))
                        .accessibilityIdentifier("plant.ahead.takeBack.\(date)")
                }
            }
        } else if progress.checkSpend(on: date).isAllowed {
            Button(L10n.Plant.cover) { ask(.spend(date, missedDate: false)) }
                .buttonStyle(CompactButtonStyle())
                .fixedSize()
                .accessibilityLabel(L10n.Plant.coverAccessibility(date))
                .accessibilityIdentifier("plant.ahead.cover.\(date)")
        }
    }
}

/// A small capsule button for a row, with a hit area of at least 44 by 44 pt (`A11Y-05`).
struct CompactButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, design: .rounded, weight: .semibold))
            .foregroundStyle(Theme.grass)
            .padding(.horizontal, 16)
            .frame(minWidth: 44, minHeight: 44)
            .background(Theme.grass.opacity(0.12), in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Capsule())
    }
}

private extension PlantSeason {
    var symbol: String {
        switch self {
        case .spring: "camera.macro"
        case .summer: "sun.max.fill"
        case .autumn: "leaf.fill"
        case .winter: "snowflake"
        }
    }
}
