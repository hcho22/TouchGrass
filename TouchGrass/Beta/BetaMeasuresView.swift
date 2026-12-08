#if DEBUG || BETA
import SwiftUI

// The beta-only measures screen (M6-T5, `OQ-31`).
//
// It exists only in Debug and Beta builds: the Beta configuration, used for TestFlight, adds the `BETA` compilation
// condition, and the Release configuration, used for the App Store, compiles everything in this folder out.
// `scripts/check-beta-build.sh` proves it on the built binaries.

extension WalkController {
    /// The success measures right now, from this Walker's records on this iPhone (`MEAS-01` to `MEAS-08`).
    func measures() -> MeasuresSnapshot {
        noteTimeZone()
        let walks = ((try? store.allWalks()) ?? []).compactMap { walk -> Measures.Walk? in
            guard let date = walk.localStartDate else { return nil }
            let progress = ProgressEngine.Walk(
                id: walk.id,
                startDate: date,
                endTime: walk.endTime,
                outcome: walk.isInProgress ? nil : walk.outcome ?? .unfinished,
                barMetAt: walk.barMetAt
            )
            return Measures.Walk(progress: progress, isHonourWalk: walk.isHonourWalk)
        }
        let spends = (try? store.progressRecords().spends) ?? []
        let lookalikes = ((try? store.allSightings()) ?? []).map { !$0.lookalike.isEmpty }
        let onboarding = (try? store.preferences()?.onboardingDate).flatMap { $0 }.flatMap(LocalDate.init)
        return Measures.evaluate(
            walks: walks, sightingsWithLookalike: lookalikes, spends: spends, onboardingDate: onboarding,
            now: now(), currentTimeZone: currentTimeZone(), timeZones: timeZoneTimeline
        )
    }
}

/// Shows the Walker's own success measures, and lets them share a counts-only summary by any channel they choose
/// (`OQ-31`, `PRIV-02`). Nothing is sent unless they pick a destination in the share sheet.
struct BetaMeasuresView: View {
    let controller: WalkController
    @State private var measures: MeasuresSnapshot?

    var body: some View {
        List {
            Section {
                Text(L10n.Beta.intro)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 4)
                    .accessibilityIdentifier("beta.intro")
            }
            if let measures {
                startSection(measures.retention)
                walksSection(measures)
                shareSection(measures)
            }
        }
        .navigationTitle(L10n.Beta.title)
        .navigationBarTitleDisplayMode(.inline)
        .reloading(from: controller.store) { measures = controller.measures() }
        .accessibilityIdentifier("beta.measures")
    }

    // MARK: MEAS-01 to MEAS-04

    @ViewBuilder
    private func startSection(_ retention: MeasuresSnapshot.Retention?) -> some View {
        Section {
            if let retention {
                MeasureRow(
                    title: L10n.Beta.activationTitle, detail: L10n.Beta.activationDetail,
                    value: L10n.Beta.check(retention.activation), identifier: "beta.activation"
                )
                MeasureRow(
                    title: L10n.Beta.day7Title, detail: L10n.Beta.day7Detail,
                    value: L10n.Beta.check(retention.day7), identifier: "beta.day7"
                )
                MeasureRow(
                    title: L10n.Beta.day30Title, detail: L10n.Beta.day30Detail,
                    value: L10n.Beta.check(retention.day30), identifier: "beta.day30"
                )
                MeasureRow(
                    title: L10n.Beta.weeklyTitle,
                    detail: L10n.Beta.weeklyDetail(weeks: retention.weeksWithWalkedDay),
                    value: L10n.Beta.weeklyValue(retention.weeklyWalkedDays),
                    identifier: "beta.weekly"
                )
            } else {
                Text(L10n.Beta.startUnknown)
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityIdentifier("beta.startUnknown")
            }
        } header: {
            Text(L10n.Beta.startHeader)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    // MARK: MEAS-05 to MEAS-08

    private func walksSection(_ measures: MeasuresSnapshot) -> some View {
        Section {
            MeasureRow(
                title: L10n.Beta.completedTitle, detail: L10n.Beta.completedDetail,
                value: L10n.Beta.ofTotal(measures.completedWalks, measures.walksEnded), identifier: "beta.completed"
            )
            MeasureRow(
                title: L10n.Beta.honourTitle, detail: L10n.Beta.honourDetail,
                value: L10n.Beta.ofTotal(measures.completedHonourWalks, measures.completedWalks), identifier: "beta.honour"
            )
            MeasureRow(
                title: L10n.Beta.lookalikesTitle, detail: L10n.Beta.lookalikesDetail,
                value: L10n.Beta.ofTotal(measures.sightingsWithLookalike, measures.sightings), identifier: "beta.lookalikes"
            )
            MeasureRow(
                title: L10n.Beta.savesTitle, detail: L10n.Beta.savesDetail,
                value: L10n.Beta.ofTotal(measures.streakFreezeSaves, measures.savableMisses), identifier: "beta.saves"
            )
        } header: {
            Text(L10n.Beta.walksHeader)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    // MARK: Sharing

    private func shareSection(_ measures: MeasuresSnapshot) -> some View {
        let summary = L10n.Beta.summary(measures, version: Bundle.main.versionDescription)
        return Section {
            Text(summary)
                .font(.footnote.monospaced())
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .padding(.vertical, 4)
                .accessibilityIdentifier("beta.summary")
            ShareLink(item: summary) {
                Label(L10n.Beta.share, systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .accessibilityIdentifier("beta.share")
        } header: {
            Text(L10n.Beta.shareHeader)
                .foregroundStyle(Theme.secondaryText)
        } footer: {
            Text(L10n.Beta.shareFooter)
                .foregroundStyle(Theme.secondaryText)
        }
    }
}

/// One measure: its name and what it counts, with its value; at accessibility text sizes the value sits under the
/// text so nothing is cut off (`A11Y-02`).
private struct MeasureRow: View {
    let title: String
    let detail: String
    let value: String
    let identifier: String
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(value)
                .font(.system(.body, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }
}

extension Bundle {
    /// The app's version and build, such as "1.0 (3)".
    var versionDescription: String {
        let short = infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return L10n.Settings.versionValue(short, build: build)
    }
}
#endif
