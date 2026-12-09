import AVFoundation
import SwiftUI

/// The camera button's destination: the permission explanation, the denied screen, or the camera itself
/// (`PERM-03`, section 7.5). The Walk keeps counting underneath whichever one shows.
struct SightingCameraFlow: View {
    let controller: WalkController
    let camera: SightingCamera
    @Environment(\.dismiss) private var dismiss
    @State private var stage: Stage = SightingCameraFlow.initialStage

    enum Stage {
        case explanation
        case denied
        case camera
    }

    private static var initialStage: Stage {
        switch CameraAuthorization.current {
        case .notDetermined: .explanation
        case .authorized: .camera
        case .denied: .denied
        }
    }

    var body: some View {
        switch stage {
        case .explanation:
            ExplanationView(
                systemImage: "camera",
                title: L10n.Camera.explainTitle,
                message: L10n.Camera.explainBody,
                primary: .init(title: L10n.Common.continue, identifier: "camera.continue") {
                    Task {
                        stage = await CameraAuthorization.request() == .authorized ? .camera : .denied
                    }
                },
                secondary: .init(title: L10n.Common.notNow, identifier: "camera.notNow") { dismiss() }
            )
        case .denied:
            ExplanationView(
                systemImage: "camera.badge.ellipsis",
                title: L10n.Camera.deniedTitle,
                message: L10n.Camera.deniedBody,
                primary: .init(title: L10n.Common.openSettings, identifier: "camera.openSettings", perform: openAppSettings),
                secondary: .init(title: L10n.Common.close, identifier: "camera.close") { dismiss() }
            )
        case .camera:
            CameraCaptureView(controller: controller, camera: camera)
        }
    }
}

/// The full-screen still camera: a shutter and a close button, and no way to reach the photo library
/// (`SIGHT-01`, `SIGHT-02`).
private struct CameraCaptureView: View {
    let controller: WalkController
    let camera: SightingCamera
    @Environment(\.dismiss) private var dismiss
    @State private var isCapturing = false
    @State private var cameraFailed = false
    @State private var saveFailed = false
    @State private var lastSighting: Sighting?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            preview
                .ignoresSafeArea()
                .accessibilityHidden(true)

            VStack {
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 48, height: 48)
                            .background(.black.opacity(0.6), in: Circle())
                    }
                    .accessibilityLabel(L10n.Camera.close)
                    .accessibilityIdentifier("camera.closeButton")
                    Spacer()
                    Text(L10n.Walk.sightings(controller.sightings.count))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(.black.opacity(0.6), in: Capsule())
                        .accessibilityIdentifier("camera.sightingCount")
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                Spacer()

                if cameraFailed || saveFailed {
                    Text(cameraFailed ? L10n.Camera.unavailable : L10n.Camera.saveFailed)
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(14)
                        .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .padding(.horizontal, 24)
                }

                Button(action: capture) {
                    ZStack {
                        Circle().strokeBorder(.white, lineWidth: 5).frame(width: 84, height: 84)
                        Circle().fill(.white).frame(width: 68, height: 68)
                            .scaleEffect(isCapturing ? 0.85 : 1)
                    }
                    .frame(width: 96, height: 96)
                    .contentShape(Circle())
                }
                .disabled(isCapturing || cameraFailed)
                .accessibilityLabel(L10n.Camera.shutter)
                .accessibilityIdentifier("camera.shutter")
                .padding(.bottom, 24)
                .opacity(lastSighting == nil ? 1 : 0)
            }

            if let sighting = lastSighting {
                SightingCard(
                    controller: controller,
                    sighting: sighting,
                    photoURL: controller.photos.url(for: sighting.photoFileName),
                    done: { lastSighting = nil },
                    delete: {
                        try? controller.deleteSighting(sighting)
                        lastSighting = nil
                    }
                )
                .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.25), value: lastSighting?.id)
        .statusBarHidden()
        .task {
            do {
                try await camera.start()
            } catch {
                cameraFailed = true
            }
        }
        .onDisappear {
            // The camera is on only while this screen is open (`BATT-03`).
            let camera = self.camera
            Task { await camera.stop() }
        }
    }

    @ViewBuilder
    private var preview: some View {
        if let session = camera.previewSession {
            CameraPreview(session: session)
        } else {
            // Debug builds in the simulator use a generated image instead of a camera.
            LinearGradient(colors: [.green.opacity(0.55), .teal.opacity(0.75)], startPoint: .top, endPoint: .bottom)
                .overlay {
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 96, weight: .ultraLight))
                        .foregroundStyle(.white.opacity(0.7))
                }
        }
    }

    private func capture() {
        guard !isCapturing else { return }
        isCapturing = true
        saveFailed = false
        let capturedAt = controller.now()
        Task {
            defer { isCapturing = false }
            do {
                let data = try await camera.capturePhoto()
                let sighting = try await controller.addSighting(photo: data, capturedAt: capturedAt)
                lastSighting = sighting
                AccessibilityNotification.Announcement(L10n.Camera.saved).post()
            } catch WalkStoreError.walkAlreadyEnded {
                dismiss()
            } catch {
                saveFailed = true
            }
        }
    }
}

/// The card shown right after a capture: the Sighting is already saved (`SIGHT-05`), and the Walker may give it a
/// Lookalike straight away (`SIGHT-07`, section 7.5).
private struct SightingCard: View {
    let controller: WalkController
    let sighting: Sighting
    let photoURL: URL
    let done: () -> Void
    let delete: () -> Void
    @State private var image: UIImage?
    @State private var isConfirmingDelete = false
    @State private var isEditingLookalike = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var card: some View {
        VStack(spacing: 16) {
            Group {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Theme.cardBackground
                }
            }
            // The photo makes room for the keyboard while the Walker types, so Done stays in reach.
            .frame(maxWidth: .infinity, maxHeight: isEditingLookalike ? 120 : 360)
            .aspectRatio(3 / 4, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .accessibilityElement()
            .accessibilityLabel(L10n.Camera.photoAccessibility(capturedAt: sighting.capturedAt))
            .accessibilityAddTraits(.isImage)

            VStack(spacing: 4) {
                Label(L10n.Camera.saved, systemImage: "checkmark.circle.fill")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(Theme.grass)
                    .accessibilityIdentifier("camera.card.saved")
                if let line = autoSaveLine {
                    Text(line)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("camera.card.autoSave")
                }
            }

            LookalikeEditor(controller: controller, sightingID: sighting.id, identifier: "camera.card.lookalike") { editing in
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { isEditingLookalike = editing }
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { cardButtons }
                VStack(spacing: 12) { cardButtons }
            }
        }
        .padding(20)
        .background(.background, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    /// Whether auto-save also put the Sighting in Photos (`JRNL-10`), or why it could not (`PERM-05`).
    private var autoSaveLine: String? {
        switch controller.photoSaver?.autoSaveOutcomes[sighting.id] {
        case .saved: L10n.Camera.autoSaved
        case .accessDenied: L10n.Camera.autoSaveDenied
        case .failed: L10n.Camera.autoSaveFailed
        case nil: nil
        }
    }

    @ViewBuilder
    private var cardButtons: some View {
        Button(role: .destructive) {
            isConfirmingDelete = true
        } label: {
            Label(L10n.Camera.delete, systemImage: "trash")
                .font(.system(.headline, design: .rounded))
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 52)
                .contentShape(Capsule())
        }
        .foregroundStyle(Theme.destructive)
        .background(Theme.destructive.opacity(0.12), in: Capsule())
        .accessibilityIdentifier("camera.card.delete")

        Button(L10n.Camera.done, action: done)
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("camera.card.done")
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            GeometryReader { proxy in
                ScrollView {
                    card
                        .padding(20)
                        .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .task {
            let url = photoURL
            image = await ThumbnailLoader.shared.thumbnail(at: url, maxPixelSize: 1200)
        }
        .confirmationDialog(L10n.Camera.deleteTitle, isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button(L10n.Camera.deleteConfirm, role: .destructive, action: delete)
            Button(L10n.Camera.deleteCancel, role: .cancel) {}
        } message: {
            Text(L10n.Camera.deleteMessage)
        }
    }
}

/// The live camera preview.
private struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer {
            // `layerClass` guarantees the layer's type.
            layer as! AVCaptureVideoPreviewLayer
        }
    }
}
