import SwiftUI

/// Chooses between Home, the Walk in progress, and the finish screen, and passes scene changes to the Walk.
struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    let controller: WalkController
    let makeCamera: () -> SightingCamera
    @State private var isWalkScreenShown = true

    var body: some View {
        ZStack {
            if let finished = controller.finishedWalk {
                FinishView(finished: finished) {
                    controller.acknowledgeFinish()
                }
                .transition(.opacity)
            } else if controller.activeWalk != nil, isWalkScreenShown {
                WalkView(controller: controller, makeCamera: makeCamera) {
                    isWalkScreenShown = false
                }
                .transition(.move(edge: .bottom))
            } else {
                HomeView(controller: controller) {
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
            case .background:
                controller.sceneDidLeaveForeground()
            default:
                break
            }
        }
    }

    private var screenKey: Int {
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
