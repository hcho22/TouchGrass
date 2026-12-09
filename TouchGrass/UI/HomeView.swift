import SwiftUI

/// The screens Home leads to.
enum AppRoute: Hashable {
    case journal
    case settings
    /// Settings, scrolled to the iCloud sync status (`SET-04`).
    case iCloudSettings
    case sighting(UUID)
    /// A date's day view in the Journal (`JRNL-03`).
    case day(LocalDate)
    /// The Plant screen (section 7.9).
    case plant
}

/// Home: the Plant, the Streak, held Streak Freezes, whether the current date is a Walked day yet, Start or the way
/// back to the Walk in progress, and links to the Journal, the Plant screen, and Settings (section 7.2).
///
/// While a missed date can still be covered, a banner names it and its deadline and spends a Streak Freeze on it after
/// a confirmation (`FRZ-04`, `FRZ-10`).
struct HomeView: View {
    let services: AppServices
    let router: NotificationRouter
    let openWalk: () -> Void

    private var controller: WalkController { services.controller }
    private var sync: SyncCoordinator { services.sync }

    @State private var path: [AppRoute] = []
    @State private var startSheet: StartSheet?
    @State private var isFieldLogShown = false
    @State private var freezeQuestion: FreezeQuestion?
    @State private var spends = 0
    @ScaledMetric(relativeTo: .largeTitle) private var plantSize: CGFloat = 170
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationStack(path: $path) {
            ActionScreen {
                // The current date, deadlines, and the Streak move on at midnight even while Home stays open (`DAY-05`).
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    content(controller.walkerProgress())
                }
            } actions: {
                bottomAction
            }
            .animation(.smooth(duration: 0.25), value: sync.isNoticeShown)
            .freezeConfirmation($freezeQuestion, held: controller.walkerProgress().heldStreakFreezes) { question in
                guard case .spend(let date, _) = question else { return }
                // The deadline may have passed while the question was open; then nothing is spent.
                if (try? controller.spendStreakFreeze(on: date)) != nil { spends += 1 }
            }
            .sensoryFeedback(.success, trigger: spends)
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .journal:
                    JournalView(controller: controller, startWalk: {
                        path = []
                        tapStart()
                    }, open: { path.append($0) })
                case .settings:
                    SettingsView(services: services)
                case .iCloudSettings:
                    SettingsView(services: services, showsICloudFirst: true)
                case .sighting(let id):
                    SightingDetailView(controller: controller, photoSaver: services.photoSaver, sightingID: id)
                case .day(let date):
                    JournalDayView(controller: controller, date: date)
                case .plant:
                    PlantScreen(controller: controller)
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
        // A tapped reminder opens Home itself, with Start ready (`REM-06`).
        .onChange(of: router.requests) {
            guard router.destination == .home else { return }
            path = []
            startSheet = nil
            isFieldLogShown = false
        }
        .sheet(item: $startSheet) { sheet in
            startSheetView(sheet)
                .interactiveDismissDisabled(sheet == .motionExplanation)
        }
        #if DEBUG
        .sheet(isPresented: $isFieldLogShown) {
            FieldLogView(controller: controller, sync: sync, scheduler: services.scheduler)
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
                .foregroundStyle(Theme.secondaryText)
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
            path = [.iCloudSettings]
        }
        .buttonStyle(SecondaryButtonStyle())
        .accessibilityIdentifier("home.syncNotice.details")
        Button(L10n.Home.syncNoticeDismiss) { sync.dismissNotice() }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityIdentifier("home.syncNotice.dismiss")
    }

    private func content(_ progress: WalkerProgress) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                if sync.isNoticeShown {
                    syncNotice
                        .transition(.opacity)
                }
                if let undone = controller.undoneStreakFreezes().first {
                    undoneNotice(spendID: undone.spendID, date: undone.date)
                }
                if let miss = progress.missToCover {
                    freezeBanner(miss, today: progress.today)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            VStack(spacing: 16) {
                plantHero(progress)
                TileRow {
                    ProgressTile.number(progress.streak, label: L10n.Plant.streak, identifier: "home.streak")
                    ProgressTile.freezes(progress.heldStreakFreezes, identifier: "home.freezes")
                }
                TodayStatusCard(controller: controller)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxHeight: .infinity)
        }
    }

    /// The Plant, its name, and its Growth Stage, which open the Plant screen (`STRK-05`, `PLANT-10`).
    private func plantHero(_ progress: WalkerProgress) -> some View {
        let look = PlantLook(progress: progress, hemisphere: .current)
        let name = controller.plantName()
        return Button {
            path.append(.plant)
        } label: {
            VStack(spacing: 10) {
                PlantArtwork(look: look, name: name, size: min(plantSize, 240))
                Text(L10n.Plant.name(name))
                    .font(Theme.titleFont)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.primary)
                // At accessibility text sizes the Growth Stage and the Wilting badge stack, so neither breaks mid-word
                // (`A11Y-02`).
                let stageLayout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: 8))
                    : AnyLayout(HStackLayout(spacing: 8))
                stageLayout {
                    Text(L10n.Plant.stageLabel(look.stage))
                        .font(.title3)
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                    if look.isWilting { WiltingBadge() }
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.Plant.accessibility(name: name, look: look))
        .accessibilityHint(L10n.Plant.openHint)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("home.plant")
    }

    /// A missed date that a Streak Freeze can still cover, its deadline, and the action to cover it (`FRZ-10`).
    private func freezeBanner(_ miss: CoverableMiss, today: LocalDate) -> some View {
        let lastDate = LocalDate(miss.deadline.addingTimeInterval(-1), in: controller.currentTimeZone())
        return VStack(alignment: .leading, spacing: 12) {
            Label {
                Text(L10n.Home.freezeBannerTitle(miss.date))
                    .font(.headline)
            } icon: {
                Image(systemName: "snowflake")
                    .foregroundStyle(Theme.frost)
            }
            Text(L10n.Home.freezeBannerBody(miss.date, until: lastDate, today: today))
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Button(L10n.Freeze.spend) {
                freezeQuestion = .spend(miss.date, missedDate: true)
            }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityIdentifier("home.freezeBanner.spend")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.freezeBanner")
    }

    /// A date this iPhone showed as covered until a merge undid its Streak Freeze (`SYNC-06`, `OQ-38`).
    private func undoneNotice(spendID: UUID, date: LocalDate) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                Text(L10n.Home.undoneTitle)
                    .font(.headline)
            } icon: {
                Image(systemName: "snowflake.slash")
                    .foregroundStyle(Theme.frost)
            }
            Text(L10n.Home.undoneBody(date))
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Button(L10n.Home.undoneDismiss) { controller.dismissUndoneStreakFreeze(spendID) }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("home.undone.dismiss")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.undone")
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
        case .ready, .readyForHonourWalk:
            // An Honour Walk needs no motion access, so it starts at once too (`HON-01`, `HON-07`).
            start()
        case .needsMotionExplanation:
            startSheet = .motionExplanation
        case .motionDenied:
            startSheet = .motionDenied
        case .motionRestricted:
            startSheet = .motionRestricted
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
            case .ready, .readyForHonourWalk:
                start()
            case .motionDenied:
                startSheet = .motionDenied
            case .motionRestricted:
                startSheet = .motionRestricted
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
        }
    }
}

/// Whether the current date is a Walked day yet (section 7.2, `WALK-13`), and, during a Walk that started before
/// midnight, which date that Walk counts for (`DAY-03`).
private struct TodayStatusCard: View {
    let controller: WalkController
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Read once per saved change, not every second: the declaration only changes with a saved change.
        let _ = controller.store.revision
        let countsElapsedTime = countsElapsedTime
        // The current date moves on at midnight even while Home stays open (`DAY-05`).
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            content(controller.walkedDays(), countsElapsedTime: countsElapsedTime)
        }
    }

    private func content(_ days: WalkedDays.Evaluation, countsElapsedTime: Bool) -> some View {
        let status = Status(days: days, walkStartDate: controller.activeWalk?.localStartDate, countsElapsedTime: countsElapsedTime)
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        return layout {
            Image(systemName: status.symbol)
                .font(.title2.weight(.semibold))
                .foregroundStyle(status.isDone ? Theme.grass : Theme.secondaryText)
                .frame(width: 48, height: 48)
                .background((status.isDone ? Theme.grass : Color.secondary).opacity(0.12), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(status.title)
                    .font(.system(.headline, design: .rounded))
                    .accessibilityIdentifier("home.today.title")
                Text(status.body)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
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

    /// Whether today's Walk counts elapsed minutes rather than walking minutes: the Walk in progress is an Honour Walk,
    /// or the next one will be (`HON-01`, `HON-08`), so the card never asks a Walker who does not walk on foot for walking.
    private var countsElapsedTime: Bool {
        if controller.activeWalk != nil { return controller.isHonourWalk }
        if case .readyForHonourWalk = controller.startReadiness { return true }
        return false
    }

    private enum Status {
        /// A Walk in progress started on an earlier date, so its outcome goes to that date (`DAY-03`).
        case walkCountsFor(LocalDate)
        /// The current date is a Walked day; more Walks are a bonus (`WALK-13`).
        case walked
        case notYet(countsElapsedTime: Bool)

        init(days: WalkedDays.Evaluation, walkStartDate: LocalDate?, countsElapsedTime: Bool) {
            if let walkStartDate, walkStartDate < days.today {
                self = .walkCountsFor(walkStartDate)
            } else {
                self = days.isTodayWalked ? .walked : .notYet(countsElapsedTime: countsElapsedTime)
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
            case .notYet(let countsElapsedTime): L10n.Home.todayNotYetBody(countsElapsedTime: countsElapsedTime)
            }
        }
    }
}

private enum StartSheet: String, Identifiable {
    case motionExplanation
    case motionDenied
    case motionRestricted

    var id: String { rawValue }
}
