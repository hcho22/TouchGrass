import SwiftUI
import UIKit

/// The app's few visual constants.
enum Theme {
    static let grass = Color.accentColor
    /// Text and icons drawn on `grass`: white in light appearance, near-black in dark, for AA contrast (`A11Y-03`).
    static let onGrass = Color("OnAccent")
    static let ringTrack = Color(uiColor: .systemGray5)
    static let cardBackground = Color(uiColor: .secondarySystemBackground)
    /// Secondary text and icons: darker than the system's secondary label in light appearance and lighter in dark, so
    /// they meet WCAG 2.2 AA contrast on the grey cards as well as on the screen's background (`A11Y-03`, M6-T1).
    static let secondaryText = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.68, green: 0.68, blue: 0.70, alpha: 1)
            : UIColor(red: 0.33, green: 0.33, blue: 0.35, alpha: 1)
    })
    /// The Wilting badge's text and icon: a dry mustard that meets AA contrast in both appearances (`A11Y-03`).
    static let wilting = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.88, green: 0.75, blue: 0.38, alpha: 1)
            : UIColor(red: 0.50, green: 0.39, blue: 0.0, alpha: 1)
    })
    /// Streak Freezes and the Journal's frost mark: an icy blue that meets AA contrast in both appearances (`A11Y-03`).
    static let frost = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.49, green: 0.77, blue: 0.96, alpha: 1)
            : UIColor(red: 0.08, green: 0.41, blue: 0.66, alpha: 1)
    })
    /// Destructive actions: a red that meets AA contrast on the screen's background and its own pale tint in both
    /// appearances, where the system red does not in light appearance (`A11Y-03`, M6-T1).
    static let destructive = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1.0, green: 0.45, blue: 0.42, alpha: 1)
            : UIColor(red: 0.75, green: 0.13, blue: 0.11, alpha: 1)
    })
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
                    .foregroundStyle(Theme.secondaryText)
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
    let value: String
    let identifier: String

    init(label: String, value: Int, identifier: String) {
        self.init(label: label, text: value.formatted(), identifier: identifier)
    }

    /// A tile whose value is already text, such as "+1".
    init(label: String, text: String, identifier: String) {
        self.label = label
        value = text
        self.identifier = identifier
    }

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(.title, design: .rounded, weight: .bold))
                .monospacedDigit()
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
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
    /// Reads the store each time the screen appears, and again after every saved change while it is on screen. A
    /// screen covered by another one in the navigation stack waits until it shows again.
    func reloading(from store: WalkStore, _ reload: @escaping () -> Void) -> some View {
        modifier(StoreReload(revision: store.revision, reload: reload))
    }
}

private struct StoreReload: ViewModifier {
    let revision: Int
    let reload: () -> Void
    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                isVisible = true
                reload()
            }
            .onDisappear { isVisible = false }
            .onChange(of: revision) {
                if isVisible { reload() }
            }
    }
}
