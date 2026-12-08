import SwiftUI

/// The Walk in progress screen (`WALK-17`, section 7.4). An Honour Walk shows elapsed minutes against the same
/// 10-minute bar instead of walking minutes, and is otherwise the same (`HON-08`).
struct WalkView: View {
    let controller: WalkController
    let makeCamera: () -> SightingCamera
    let minimize: () -> Void

    @State private var cameraPresentation: CameraPresentation?
    @State private var pendingConfirmation: WalkProgress.Missing?
    @State private var isFinishing = false
    @State private var screenHeight: CGFloat = 874
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let progress = controller.progress
        ActionScreen {
            VStack(spacing: 24) {
                HStack {
                    Button(action: minimize) {
                        Image(systemName: "chevron.down")
                            .font(.title3.weight(.semibold))
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(L10n.Walk.minimize)
                    .accessibilityIdentifier("walk.minimize")
                    Spacer()
                }
                .padding(.horizontal, -12)

                ProgressRing(
                    size: ringSize,
                    fraction: min(1, progress.walkingSeconds / WalkRules.barSeconds),
                    minutes: progress.walkingMinutes,
                    isComplete: controller.isBarMet,
                    isHonourWalk: controller.isHonourWalk,
                    reduceMotion: reduceMotion
                )

                VStack(spacing: 14) {
                    statusLine
                    Label {
                        Text(L10n.Walk.sightings(progress.sightingCount))
                    } icon: {
                        Image(systemName: "camera.viewfinder")
                    }
                    .font(.body.weight(.medium))
                    .accessibilityIdentifier("walk.sightingCount")
                }

            }
            .padding(.horizontal, 24)
        } actions: {
            // Pinned with the actions so it is always on screen, even on the smallest iPhone (`WALK-17`).
            if controller.isBarMet {
                Label {
                    Text(L10n.Walk.barMet)
                } icon: {
                    Image(systemName: "checkmark.seal.fill")
                        .symbolEffect(.bounce, value: controller.isBarMet)
                }
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(Theme.grass)
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
                .background(Theme.grass.opacity(0.12), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .accessibilityIdentifier("walk.barMet")
                .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
            }
            Button {
                cameraPresentation = CameraPresentation(camera: makeCamera())
            } label: {
                VStack(spacing: 10) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(Theme.onGrass)
                        .frame(width: 92, height: 92)
                        .background(Theme.grass, in: Circle())
                    Text(L10n.Walk.camera)
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(Theme.grass)
                        .multilineTextAlignment(.center)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("walk.camera")

            Button(L10n.Walk.finish, action: tapFinish)
                .buttonStyle(SecondaryButtonStyle())
                .disabled(isFinishing)
                .accessibilityIdentifier("walk.finish")
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.4), value: controller.isBarMet)
        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { screenHeight = $0 }
        .sensoryFeedback(.success, trigger: controller.isBarMet) { _, isMet in isMet }
        .fullScreenCover(item: $cameraPresentation) { presentation in
            SightingCameraFlow(controller: controller, camera: presentation.camera)
        }
        .alert(
            L10n.Walk.confirmTitle,
            isPresented: Binding(get: { pendingConfirmation != nil }, set: { if !$0 { pendingConfirmation = nil } }),
            presenting: pendingConfirmation
        ) { _ in
            Button(L10n.Walk.keepWalking, role: .cancel) {}
                .accessibilityIdentifier("walk.confirm.keepWalking")
            Button(L10n.Walk.finishAnyway, role: .destructive) { finish() }
                .accessibilityIdentifier("walk.confirm.finishAnyway")
        } message: { missing in
            Text(L10n.Walk.confirmMessage(missing, honour: controller.isHonourWalk))
        }
    }

    private var statusLine: some View {
        let (text, symbol, tint): (String, String, Color) = switch controller.countingState {
        case .counting: (L10n.Walk.statusCounting, "figure.walk", Theme.grass)
        case .notCounting: (L10n.Walk.statusPaused, "pause.circle", Theme.secondaryText)
        case .unavailable: (L10n.Walk.statusUnavailable, "exclamationmark.triangle", .orange)
        case .elapsedTime: (L10n.Walk.statusHonour, "hand.raised.fill", Theme.grass)
        }
        return Label {
            Text(text)
        } icon: {
            Image(systemName: symbol)
        }
        .font(.body.weight(.semibold))
        .foregroundStyle(tint)
        .multilineTextAlignment(.center)
        .accessibilityIdentifier("walk.status")
    }

    /// The ring shrinks on short screens so the status lines stay above the pinned actions.
    private var ringSize: CGFloat {
        min(240, max(170, screenHeight - 470))
    }

    private func tapFinish() {
        if let missing = controller.missingForCompletion {
            pendingConfirmation = missing
        } else {
            finish()
        }
    }

    private func finish() {
        isFinishing = true
        Task {
            await controller.finish()
            isFinishing = false
        }
    }
}

/// One opening of the camera screen, holding the camera it uses so the Walk screen's frequent refreshes never
/// replace a running camera with a new one.
private struct CameraPresentation: Identifiable {
    let id = UUID()
    let camera: SightingCamera
}

/// Walking minutes against the 10-minute bar, or an Honour Walk's elapsed minutes (`HON-08`).
private struct ProgressRing: View {
    var size: CGFloat
    var fraction: Double
    var minutes: Int
    var isComplete: Bool
    var isHonourWalk: Bool
    var reduceMotion: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Theme.ringTrack, lineWidth: 20)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(Theme.grass, style: StrokeStyle(lineWidth: 20, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.5), value: fraction)
                VStack(spacing: 2) {
                    Text(minutes, format: .number)
                        .font(.system(size: size * 0.32, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(reduceMotion ? .identity : .numericText(value: Double(minutes)))
                        .minimumScaleFactor(0.5)
                        .accessibilityIdentifier("walk.minutes")
                    if !dynamicTypeSize.isAccessibilitySize {
                        caption
                    }
                }
                .padding(size * 0.15)
            }
            .frame(width: size, height: size)
            // At the largest text sizes the caption moves under the ring so it is never squeezed (`A11Y-02`).
            if dynamicTypeSize.isAccessibilitySize {
                caption
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.Walk.minutesAccessibility(minutes: minutes, honour: isHonourWalk))
        .accessibilityIdentifier("walk.ring")
    }

    private var caption: some View {
        Text(L10n.Walk.minutesCaption(honour: isHonourWalk))
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Theme.secondaryText)
            .multilineTextAlignment(.center)
    }
}
