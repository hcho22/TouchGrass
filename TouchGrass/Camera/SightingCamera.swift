@preconcurrency import AVFoundation
import Foundation

enum SightingCameraError: Error {
    case unavailable
    case captureFailed
}

/// The in-app still camera, the only way a Sighting can be made (`SIGHT-01`, `SIGHT-02`).
nonisolated protocol SightingCamera: AnyObject, Sendable {
    /// The live session to preview, or `nil` when the camera is simulated.
    var previewSession: AVCaptureSession? { get }
    func start() async throws
    /// Stops the camera. Called as soon as the camera screen closes (`BATT-03`).
    func stop() async
    /// Takes a still photo: HEIC when the device supports it, never video or Live Photo (`SIGHT-04`, `OQ-21`).
    func capturePhoto() async throws -> Data
}

/// What iOS reports about camera access.
enum CameraAuthorization: Equatable {
    case notDetermined
    case authorized
    case denied

    static var current: CameraAuthorization {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .notDetermined: .notDetermined
        case .authorized: .authorized
        default: .denied
        }
    }

    static func request() async -> CameraAuthorization {
        _ = await AVCaptureDevice.requestAccess(for: .video)
        return current
    }
}

/// The back camera through AVFoundation, configured for still photos only.
nonisolated final class DeviceSightingCamera: NSObject, SightingCamera, @unchecked Sendable {
    // All session work happens on `queue`; `pending` is guarded by `lock`.
    private let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "TouchGrass.camera")
    private let lock = NSLock()
    private var isConfigured = false
    private var rotationCoordinator: AVCaptureDevice.RotationCoordinator?
    private var pending: [Int64: CheckedContinuation<Data, Error>] = [:]

    var previewSession: AVCaptureSession? { session }

    func start() async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async { [self] in
                do {
                    try configureIfNeeded()
                    if !session.isRunning { session.startRunning() }
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func stop() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            queue.async { [self] in
                if session.isRunning { session.stopRunning() }
                continuation.resume()
            }
        }
    }

    func capturePhoto() async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { [self] in
                guard session.isRunning, output.connection(with: .video) != nil else {
                    continuation.resume(throwing: SightingCameraError.unavailable)
                    return
                }
                let settings: AVCapturePhotoSettings
                if output.availablePhotoCodecTypes.contains(.hevc) {
                    settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
                } else {
                    settings = AVCapturePhotoSettings()
                }
                settings.flashMode = .off
                // Keep the photo upright however the phone is held.
                if let connection = output.connection(with: .video), let angle = rotationCoordinator?.videoRotationAngleForHorizonLevelCapture,
                   connection.isVideoRotationAngleSupported(angle) {
                    connection.videoRotationAngle = angle
                }
                lock.withLock { pending[settings.uniqueID] = continuation }
                output.capturePhoto(with: settings, delegate: self)
            }
        }
    }

    private func configureIfNeeded() throws {
        guard !isConfigured else { return }
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
            throw SightingCameraError.unavailable
        }
        let input = try AVCaptureDeviceInput(device: device)

        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .photo
        guard session.canAddInput(input), session.canAddOutput(output) else {
            throw SightingCameraError.unavailable
        }
        session.addInput(input)
        session.addOutput(output)
        // Stills only: no Live Photo, and no movie output is ever added (`SIGHT-04`).
        output.isLivePhotoCaptureEnabled = false
        output.maxPhotoQualityPrioritization = .balanced
        rotationCoordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
        isConfigured = true
    }
}

nonisolated extension DeviceSightingCamera: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let continuation = lock.withLock { pending.removeValue(forKey: photo.resolvedSettings.uniqueID) }
        if let error {
            continuation?.resume(throwing: error)
        } else if let data = photo.fileDataRepresentation() {
            continuation?.resume(returning: data)
        } else {
            continuation?.resume(throwing: SightingCameraError.captureFailed)
        }
    }
}
