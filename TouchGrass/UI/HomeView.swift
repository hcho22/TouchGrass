import SwiftUI

/// The screens Home leads to.
enum AppRoute: Hashable {
    case journal
    case settings
    case sighting(UUID)
    /// A date's day view in the Journal (`JRNL-03`).
    case day(LocalDate)
}

/// Home: Start, or the way back to the Walk in progress, whether the current date is a Walked day yet, and links
/// to the Journal and Settings (section 7.2).
///
/// The Plant, the Streak, and Streak Freezes arrive with M4.
struct HomeView: View {
    let controller: WalkController
    let sync: SyncCoordinator
    let photoSaver: PhotoSaver
    let openWalk: () -> Void

    @State private var path: [AppRoute] = []
    @State private var startSheet: StartSheet?
    @State private var isFieldLogShown = false
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 140
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationStack(path: $path) {
            ActionScreen {
                VStack(spacing: 0) {
                    if sync.isNoticeShown {
                        syncNotice
                            .padding(.horizontal, 20)
                            .padding(.top, 8)
                            .transition(.opacity)
                    }
                    VStack(spacing: 8) {
                        hero
                        TodayStatusCard(controller: controller)
                            .padding(.horizontal, 20)
                    }
                    .frame(maxHeight: .infinity)
                }
            } actions: {
                bottomAction
            }
            .animation(.smooth(duration: 0.25), value: sync.isNoticeShown)
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .journal:
                    JournalView(controller: controller, startWalk: {
                        path = []
                        tapStart()
                    }, open: { path.append($0) })
                case .settings:
                    SettingsView(sync: sync, photoSaver: photoSaver)
                case .sighting(let id):
                    SightingDetailView(controller: controller, photoSaver: photoSaver, sightingID: id)
                case .day(let date):
                    JournalDayView(controller: controller, date: date)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink(value: AppRoute.journal) {
                        Image(systemName: "book.pages")
                    }
                    .accessibilityLabel(L10n.Home.journal)
                    .accessibilityIdentifier("home.journal")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: AppRoute.settings) {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel(L10n.Home.settings)
                    .accessibilityIdentifier("home.settings")
                }
                #if DEBUG
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isFieldLogShown = true
                    } label: {
                        Image(systemName: "list.bullet.clipboard")
                    }
                    .accessibilityLabel(Text(verbatim: "Field log"))
                    .accessibilityIdentifier("home.fieldLog")
                }
                #endif
            }
        }
        .sheet(item: $startSheet) { sheet in
            startSheetView(sheet)
                .interactiveDismissDisabled(sheet == .motionExplanation)
        }
        #if DEBUG
        .sheet(isPresented: $isFieldLogShown) {
            FieldLogView(controller: controller, sync: sync)
        }
        #endif
    }

    /// The one-time notice that sync stopped working; the data stays on this phone (`OFF-03`).
    private var syncNotice: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                Text(L10n.Home.syncNoticeTitle)
                    .font(.headline)
            } icon: {
                Image(systemName: "exclamationmark.icloud")
                    .foregroundStyle(.orange)
            }
            Text(L10n.Home.syncNoticeBody)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { noticeButtons }
                VStack(spacing: 10) { noticeButtons }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.syncNotice")
    }

    @ViewBuilder
    private var noticeButtons: some View {
        Button(L10n.Home.syncNoticeDetails) {
            sync.dismissNotice()
            path = [.settings]
        }
        .buttonStyle(SecondaryButtonStyle())
        .accessibilityIdentifier("home.syncNotice.details")
        Button(L10n.Home.syncNoticeDismiss) { sync.dismissNotice() }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityIdentifier("home.syncNotice.dismiss")
    }

    private var hero: some View {
        VStack(spacing: 24) {
            Image(systemName: "figure.walk")
                .font(.system(size: heroSize * 0.42, weight: .semibold))
                .foregroundStyle(Theme.grass)
                .frame(width: min(heroSize, 200), height: min(heroSize, 200))
                .background(Theme.grass.opacity(0.12), in: Circle())
                .accessibilityHidden(true)
            VStack(spacing: 12) {
                Text(L10n.Home.title)
                    .font(Theme.titleFont)
                    .accessibilityAddTraits(.isHeader)
                Text(L10n.Home.tagline)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 24)
    }

    @ViewBuilder
    private var bottomAction: some View {
        if controller.activeWalk != nil {
            Button(action: openWalk) {
                HStack(spacing: 12) {
                    if !dynamicTypeSize.isAccessibilitySize {
                        Image(systemName: "figure.walk.motion")
                            .font(.title3)
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.Home.backToWalk)
                            .font(.system(.headline, design: .rounded))
                        Text(L10n.Home.walkInProgress(minutes: controller.progress.walkingMinutes))
                            .font(.subheadline)
                            .opacity(0.85)
                    }
                    Spacer(minLength: 0)
                    if !dynamicTypeSize.isAccessibilitySize {
                        Image(systemName: "chevron.up")
                            .font(.headline)
                            .accessibilityHidden(true)
                    }
                }
                .foregroundStyle(Theme.onGrass)
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, minHeight: 64)
                .background(Theme.grass, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("home.backToWalk")
        } else {
            Button(L10n.Home.start, action: tapStart)
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("home.start")
        }
    }

    // MARK: Starting a Walk (section 7.3)

    private func tapStart() {
        switch controller.startReadiness {
        case .ready:
            start()
        case .needsMotionExplanation:
            startSheet = .motionExplanation
        case .motionDenied:
            startSheet = .motionDenied
        case .motionRestricted:
            startSheet = .motionRestricted
        case .motionUnavailable:
            startSheet = .motionUnavailable
        case .walkInProgress:
            openWalk()
        }
    }

    private func start() {
        do {
            try controller.startWalk()
            openWalk()
        } catch {
            // Start is only offered when no Walk is in progress, so this cannot normally happen.
            openWalk()
        }
    }

    private func requestMotionAccess() {
        Task {
            let readiness = await controller.requestMotionAccess()
            startSheet = nil
            switch readiness {
            case .ready:
                start()
            case .motionDenied:
                startSheet = .motionDenied
            case .motionRestricted:
                startSheet = .motionRestricted
            case .motionUnavailable:
                startSheet = .motionUnavailable
            case .needsMotionExplanation, .walkInProgress:
                break
            }
        }
    }

    @ViewBuilder
    private func startSheetView(_ sheet: StartSheet) -> some View {
        switch sheet {
        case .motionExplanation:
            ExplanationView(
                systemImage: "figure.walk.motion",
                title: L10n.Motion.explainTitle,
                message: L10n.Motion.explainBody,
                primary: .init(title: L10n.Common.continue, identifier: "motion.continue", perform: requestMotionAccess),
                secondary: .init(title: L10n.Common.notNow, identifier: "motion.notNow") { startSheet = nil }
            )
        case .motionDenied, .motionRestricted:
            ExplanationView(
                systemImage: "hand.raised",
                title: L10n.Motion.deniedTitle,
                message: sheet == .motionDenied ? L10n.Motion.deniedBody : L10n.Motion.restrictedBody,
                primary: .init(title: L10n.Common.openSettings, identifier: "motion.openSettings", perform: openAppSettings),
                secondary: .init(title: L10n.Common.close, identifier: "motion.close") { startSheet = nil }
            )
        case .motionUnavailable:
            ExplanationView(
                systemImage: "sensor",
                title: L10n.Motion.unavailableTitle,
                message: L10n.Motion.unavailableBody,
                primary: .init(title: L10n.Common.close, identifier: "motion.close") { startSheet = nil }
            )
        }
    }
}

/// Whether the current date is a Walked day yet (section 7.2, `WALK-13`), and, during a Walk that started before
/// midnight, which date that Walk counts for (`DAY-03`).
private struct TodayStatusCard: View {
    let controller: WalkController
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // The current date moves on at midnight even while Home stays open (`DAY-05`).
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            content(controller.walkedDays())
        }
    }

    private func content(_ days: WalkedDays.Evaluation) -> some View {
        let status = Status(days: days, walkStartDate: controller.activeWalk?.localStartDate)
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        return layout {
            Image(systemName: status.symbol)
                .font(.title2.weight(.semibold))
                .foregroundStyle(status.isDone ? Theme.grass : .secondary)
                .frame(width: 48, height: 48)
                .background((status.isDone ? Theme.grass : Color.secondary).opacity(0.12), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(status.title)
                    .font(.system(.headline, design: .rounded))
                    .accessibilityIdentifier("home.today.title")
                Text(status.body)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home.today")
    }

    private enum Status {
        /// A Walk in progress started on an earlier date, so its outcome goes to that date (`DAY-03`).
        case walkCountsFor(LocalDate)
        /// The current date is a Walked day; more Walks are a bonus (`WALK-13`).
        case walked
        case notYet

        init(days: WalkedDays.Evaluation, walkStartDate: LocalDate?) {
            if let walkStartDate, walkStartDate < days.today {
                self = .walkCountsFor(walkStartDate)
            } else {
                self = days.isTodayWalked ? .walked : .notYet
            }
        }

        var isDone: Bool { if case .walked = self { true } else { false } }

        var symbol: String {
            switch self {
            case .walkCountsFor: "moon.stars.fill"
            case .walked: "checkmark.seal.fill"
            case .notYet: "sun.max.fill"
            }
        }

        var title: String {
            switch self {
            case .walkCountsFor(let date): L10n.Home.walkCountsForTitle(date)
            case .walked: L10n.Home.todayWalkedTitle
            case .notYet: L10n.Home.todayNotYetTitle
            }
        }

        var body: String {
            switch self {
            case .walkCountsFor(let date): L10n.Home.walkCountsForBody(date)
            case .walked: L10n.Home.todayWalkedBody
            case .notYet: L10n.Home.todayNotYetBody
            }
        }
    }
}

private enum StartSheet: String, Identifiable {
    case motionExplanation
    case motionDenied
    case motionRestricted
    case motionUnavailable

    var id: String { rawValue }
}
