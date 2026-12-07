#if DEBUG
@preconcurrency import AVFoundation
import UIKit

/// A stand-in camera for the simulator, which has none: each capture is a generated still image.
nonisolated final class SimulatedSightingCamera: SightingCamera, @unchecked Sendable {
    private let lock = NSLock()
    private var captureCount = 0

    var previewSession: AVCaptureSession? { nil }

    func start() async throws {}
    func stop() async {}

    func capturePhoto() async throws -> Data {
        let index = lock.withLock {
            captureCount += 1
            return captureCount
        }
        let size = CGSize(width: 1200, height: 1600)
        let hue = CGFloat((index * 47) % 360) / 360
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            let colors = [
                UIColor(hue: hue, saturation: 0.45, brightness: 0.85, alpha: 1).cgColor,
                UIColor(hue: (hue + 0.12).truncatingRemainder(dividingBy: 1), saturation: 0.6, brightness: 0.55, alpha: 1).cgColor,
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            }
            let label = "Simulated #\(index)" as NSString
            label.draw(
                at: CGPoint(x: 80, y: size.height - 220),
                withAttributes: [.font: UIFont.systemFont(ofSize: 96, weight: .bold), .foregroundColor: UIColor.white]
            )
        }
        guard let data = image.heicData() ?? image.jpegData(compressionQuality: 0.9) else {
            throw SightingCameraError.captureFailed
        }
        return data
    }
}
#endif
