import Foundation

extension Bundle {
    /// The app's version and build, such as "1.0 (3)".
    var versionDescription: String {
        let short = infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return L10n.Settings.versionValue(short, build: build)
    }
}
