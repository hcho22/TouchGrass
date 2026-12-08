import SwiftUI
import UIKit

/// The app's few visual constants.
enum Theme {
    static let grass = Color.accentColor
    /// Text and icons drawn on `grass`: white in light appearance, near-black in dark, for AA contrast (`A11Y-03`).
    static let onGrass = Color("OnAccent")
    static let ringTrack = Color(uiColor: .systemGray5)
    static let cardBackground = Color(uiColor: .secondarySystemBackground)
    static let titleFont = Font.system(.largeTitle, design: .rounded, weight: .bold)
    static let headlineFont = Font.system(.title2, design: .rounded, weight: .bold)
}

/// The full-width capsule button used for each screen's main action.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded))
            .foregroundStyle(Theme.onGrass)
            .multilineTextAlignment(.center)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, 20)
            .background(Theme.grass.opacity(isEnabled ? 1 : 0.4), in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(Capsule())
    }
}

/// The quieter capsule button for secondary actions.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded))
            .foregroundStyle(Theme.grass)
            .multilineTextAlignment(.center)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 20)
            .background(Theme.grass.opacity(0.12), in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Capsule())
    }
}

/// A screen that explains a permission or why something cannot happen, with up to two actions.
///
/// Permission copy is clear first and cheeky second (`VOICE-03`).
struct ExplanationView: View {
    struct Action {
        var title: String
        var identifier: String
        var perform: () -> Void
    }

    var systemImage: String
    var title: String
    var message: String
    var primary: Action
    var secondary: Action?

    var body: some View {
        ActionScreen {
            VStack(spacing: 20) {
                Image(systemName: systemImage)
                    .font(.system(size: 52, weight: .semibold))
                    .foregroundStyle(Theme.grass)
                    .frame(width: 104, height: 104)
                    .background(Theme.grass.opacity(0.12), in: Circle())
                    .accessibilityHidden(true)
                    .padding(.top, 48)
                Text(title)
                    .font(Theme.headlineFont)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(message)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 28)
        } actions: {
            Button(primary.title, action: primary.perform)
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier(primary.identifier)
            if let secondary {
                Button(secondary.title, action: secondary.perform)
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityIdentifier(secondary.identifier)
            }
        }
    }
}

/// A screen whose content scrolls above its actions.
///
/// At standard text sizes the actions stay pinned to the bottom so they are always in reach, even on the
/// smallest iPhone. At accessibility text sizes they follow the content and everything scrolls together, so
/// nothing is hidden or truncated behind pinned buttons (`A11Y-02`).
struct ActionScreen<Content: View, Actions: View>: View {
    @ViewBuilder var content: Content
    @ViewBuilder var actions: Actions
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        content
                        Spacer(minLength: 32)
                        actionStack
                    }
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        } else {
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        content
                        Spacer(minLength: 16)
                    }
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .safeAreaInset(edge: .bottom) {
                actionStack
                    .padding(.top, 12)
                    .background(.background)
            }
        }
    }

    private var actionStack: some View {
        VStack(spacing: 12) {
            actions
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }
}

/// Opens Touch Grass's page in the system Settings app (`PERM-02`, `PERM-03`).
@MainActor
func openAppSettings() {
    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
    UIApplication.shared.open(url)
}

/// Loads Sighting photos scaled down for display, off the main thread and one photo at a time.
///
/// Each decode keeps a CPU core busy, and the Journal asks for one per visible cell at once. Running them all
/// together can occupy every core of a small device and starve the rest of the app, so they take turns here.
actor ThumbnailLoader {
    static let shared = ThumbnailLoader()

    /// The photo at `url` no larger than `maxPixelSize` on its long side, without decoding the full-size image.
    func thumbnail(at url: URL, maxPixelSize: Int) -> UIImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: image)
    }
}

/// A number with a label under it, on a card.
struct StatTile: View {
    let label: String
    let value: Int
    let identifier: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value, format: .number)
                .font(.system(.title, design: .rounded, weight: .bold))
                .monospacedDigit()
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .padding(.horizontal, 8)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }
}

extension View {
    /// Reads the store on appear and right after each change, except that changes arriving in a quick burst, such as
    /// saving a Lookalike as the Walker types, are read once the burst settles rather than on every keystroke.
    func reloading(from store: WalkStore, _ reload: @escaping () -> Void) -> some View {
        modifier(StoreReload(revision: store.revision, reload: reload))
    }
}

private struct StoreReload: ViewModifier {
    static let burstWindow = Duration.milliseconds(300)

    let revision: Int
    let reload: () -> Void
    @State private var lastChange: ContinuousClock.Instant?

    func body(content: Content) -> some View {
        content.task(id: revision) {
            let now = ContinuousClock.now
            let isBurst = lastChange.map { now - $0 < Self.burstWindow } ?? false
            lastChange = now
            if isBurst {
                do { try await Task.sleep(for: Self.burstWindow) } catch { return }
            }
            reload()
        }
    }
}
