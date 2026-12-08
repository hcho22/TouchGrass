import SwiftUI

/// The explanations around add-only Photos access (`PERM-05`, `PRIV-01`): one before the system prompt the first
/// time, and one with a Settings link when access is off.
enum PhotosSheet: String, Identifiable {
    /// Shown before the first system prompt.
    case explanation
    /// Access is off, and "Save to Photos" could not save.
    case denied
    /// Access is off, so auto-save stayed or turned off.
    case autoSaveDenied

    var id: String { rawValue }
}

extension View {
    /// Presents `sheet`. Continue on the explanation closes it and calls `continueToPrompt`, which shows the system
    /// prompt and carries on with whatever needed access.
    func photosAccessSheets(_ sheet: Binding<PhotosSheet?>, continueToPrompt: @escaping () -> Void) -> some View {
        self.sheet(item: sheet) { shown in
            PhotosAccessSheetView(sheet: shown) {
                sheet.wrappedValue = nil
                continueToPrompt()
            } close: {
                sheet.wrappedValue = nil
            }
        }
    }
}

private struct PhotosAccessSheetView: View {
    let sheet: PhotosSheet
    let continueToPrompt: () -> Void
    let close: () -> Void

    var body: some View {
        switch sheet {
        case .explanation:
            ExplanationView(
                systemImage: "photo.badge.plus",
                title: L10n.Photos.explainTitle,
                message: L10n.Photos.explainBody,
                primary: .init(title: L10n.Common.continue, identifier: "photos.continue", perform: continueToPrompt),
                secondary: .init(title: L10n.Common.notNow, identifier: "photos.notNow", perform: close)
            )
            .interactiveDismissDisabled()
        case .denied, .autoSaveDenied:
            ExplanationView(
                systemImage: "photo.badge.exclamationmark",
                title: L10n.Photos.deniedTitle,
                message: sheet == .denied ? L10n.Photos.deniedBody : L10n.Photos.autoSaveDeniedBody,
                primary: .init(title: L10n.Common.openSettings, identifier: "photos.openSettings", perform: openAppSettings),
                secondary: .init(title: L10n.Common.close, identifier: "photos.close", perform: close)
            )
        }
    }
}

/// A short confirmation that floats at the bottom of the screen, such as "Saved to Photos" (`JRNL-09`).
struct ConfirmationToast: View {
    let text: String
    let systemImage: String

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.system(.subheadline, design: .rounded, weight: .semibold))
            .foregroundStyle(Theme.onGrass)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(Theme.grass, in: Capsule())
            .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
            .accessibilityIdentifier("toast")
    }
}
