import SwiftUI

/// Chooses between onboarding, Home, the Walk in progress, and the finish screen, passes scene changes to the Walk
/// and to sync, keeps the daily reminders in step, and follows tapped notifications.
struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    let services: AppServices
    let router: NotificationRouter
    @State private var isWalkScreenShown = true

    private var controller: WalkController { services.controller }
    private var sync: SyncCoordinator { services.sync }
    private var onboarding: Onboarding { services.onboarding }
    private var scheduler: ReminderScheduler { services.scheduler }

    var body: some View {
        ZStack {
            if !onboarding.isDone {
                OnboardingView(onboarding: onboarding, controller: controller, scheduler: scheduler)
                    .transition(.opacity)
            } else if let finished = controller.finishedWalk {
                let progress = controller.walkerProgress()
                FinishView(
                    finished: finished,
                    moment: progress.moment(forWalk: finished.id),
                    today: progress.today,
                    plantName: controller.plantName()
                ) {
                    controller.acknowledgeFinish()
                }
                .transition(.opacity)
            } else if controller.activeWalk != nil, isWalkScreenShown {
                WalkView(controller: controller, makeCamera: services.makeCamera) {
                    isWalkScreenShown = false
                }
                .transition(.move(edge: .bottom))
            } else {
                HomeView(services: services, router: router) {
                    isWalkScreenShown = true
                }
                .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.3), value: screenKey)
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .active:
                Task { await controller.sceneDidBecomeActive() }
                if onboarding.hasCheckedICloud {
                    Task { await sync.sceneDidBecomeActive() }
                }
                // Permission may have changed in the Settings app, and the date may have moved on.
                rescheduleReminders()
            case .background:
                controller.sceneDidLeaveForeground()
                sync.sceneDidLeaveForeground()
            default:
                break
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            // The current date follows the phone's new time zone at once (`DAY-05`, `DAY-08`), and so do the
            // reminders (`REM-08`).
            controller.noteTimeZone()
            rescheduleReminders()
        }
        // Any saved change, from this device or another, may change a reminder: a Walk, a Streak Freeze, the Plant's
        // name, or the reminder settings (`REM-03`, `SET-06`). Unchanged inputs are skipped cheaply.
        .onChange(of: controller.store.revision) { rescheduleReminders() }
        .onChange(of: onboarding.isDone) { rescheduleReminders() }
        .onChange(of: router.requests) { follow(router.destination) }
        .task(id: onboarding.generation) {
            // The restore check runs before anything else syncs, then normal syncing takes over (`ONB-06`).
            guard !onboarding.isDone else { return }
            await onboarding.runRestoreCheck(sync)
            await sync.sceneDidBecomeActive()
        }
        .task {
            // The date moves on at midnight while the app stays open; the reminders follow it.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                rescheduleReminders()
            }
        }
        .onAppear { follow(router.destination) }
    }

    private func rescheduleReminders() {
        guard onboarding.isDone else { return }
        scheduler.reschedule()
    }

    /// A tapped reminder opens Home with Start ready (`REM-06`); a tapped nudge opens the Walk (`REM-09`).
    private func follow(_ destination: NotificationRouter.Destination?) {
        switch destination {
        case .home: isWalkScreenShown = false
        case .walk: isWalkScreenShown = true
        case nil: break
        }
    }

    private var screenKey: Int {
        if !onboarding.isDone { return 3 }
        if controller.finishedWalk != nil { return 2 }
        return controller.activeWalk != nil && isWalkScreenShown ? 1 : 0
    }
}

/// Shown when the on-device store cannot be opened, instead of crashing.
struct StorageErrorView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "externaldrive.badge.exclamationmark")
                .font(.system(size: 48))
                .foregroundStyle(Theme.secondaryText)
                .accessibilityHidden(true)
            Text(L10n.Errors.storageTitle)
                .font(Theme.headlineFont)
                .multilineTextAlignment(.center)
            Text(L10n.Errors.storageBody)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(32)
    }
}
