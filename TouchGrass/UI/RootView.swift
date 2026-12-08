import SwiftUI

/// Chooses between the first-launch restore check, Home, the Walk in progress, and the finish screen, and
/// passes scene changes to the Walk and to sync.
struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    let controller: WalkController
    let sync: SyncCoordinator
    let firstLaunch: FirstLaunch
    let photoSaver: PhotoSaver
    let makeCamera: () -> SightingCamera
    @State private var isWalkScreenShown = true

    var body: some View {
        ZStack {
            if firstLaunch.phase != .done {
                FirstLaunchView(firstLaunch: firstLaunch, store: controller.store)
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
                WalkView(controller: controller, makeCamera: makeCamera) {
                    isWalkScreenShown = false
                }
                .transition(.move(edge: .bottom))
            } else {
                HomeView(controller: controller, sync: sync, photoSaver: photoSaver) {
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
                if firstLaunch.phase == .done {
                    Task { await sync.sceneDidBecomeActive() }
                }
            case .background:
                controller.sceneDidLeaveForeground()
                sync.sceneDidLeaveForeground()
            default:
                break
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            // The current date follows the phone's new time zone at once (`DAY-05`, `DAY-08`).
            controller.noteTimeZone()
        }
        .task {
            // The restore check runs before anything else syncs, then normal syncing takes over (`ONB-06`).
            guard firstLaunch.phase == .checking else { return }
            await firstLaunch.run(sync)
            await sync.sceneDidBecomeActive()
        }
    }

    private var screenKey: Int {
        if firstLaunch.phase != .done { return 3 }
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
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(L10n.Errors.storageTitle)
                .font(Theme.headlineFont)
                .multilineTextAlignment(.center)
            Text(L10n.Errors.storageBody)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
    }
}
