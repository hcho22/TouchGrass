import SwiftUI

/// Home, in its M1 form: Start, or the way back to the Walk in progress.
///
/// The Plant, the Streak, and the day's status arrive with later milestones (section 7.2).
struct HomeView: View {
    let controller: WalkController
    let openWalk: () -> Void

    @State private var startSheet: StartSheet?
    @State private var isFieldLogShown = false
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 140
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationStack {
            ActionScreen {
                hero
                    .frame(maxHeight: .infinity)
            } actions: {
                bottomAction
            }
            .toolbar {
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
            FieldLogView(controller: controller)
        }
        #endif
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

private enum StartSheet: String, Identifiable {
    case motionExplanation
    case motionDenied
    case motionRestricted
    case motionUnavailable

    var id: String { rawValue }
}
