import Foundation
import MachO
import Testing
@testable import TouchGrass

/// Platform guardrails checked against the built app (`PLAT-03`, `PLAT-04`, `PLAT-05`, `BATT-01`, `PRIV-01`).
@Suite("Platform guardrails")
struct GuardrailTests {
    let info = Bundle.main.infoDictionary ?? [:]

    @Test func noLocationUsageDescription() {
        let locationKeys = info.keys.filter { $0.hasPrefix("NSLocation") }
        #expect(locationKeys.isEmpty, "PLAT-04: Info.plist must not ask for location: \(locationKeys)")
    }

    @Test func noBackgroundModes() {
        #expect(info["UIBackgroundModes"] == nil, "BATT-01: no background execution during a Walk")
    }

    @Test func onlyCameraMotionAndPhotosAddingPurposeStrings() {
        // M1 asks for camera and motion, M3 for adding to Photos; notifications arrive in M5. Never Photos reading,
        // location, contacts, or Health (PERM-06).
        let usage = Set(info.keys.filter { $0.hasSuffix("UsageDescription") })
        #expect(usage == ["NSCameraUsageDescription", "NSMotionUsageDescription", "NSPhotoLibraryAddUsageDescription"])
    }

    @Test(arguments: ["NSCameraUsageDescription", "NSMotionUsageDescription", "NSPhotoLibraryAddUsageDescription"])
    func purposeStringsComeFromTheCatalog(key: String) throws {
        let plain = try #require(info[key] as? String)
        #expect(!plain.isEmpty)
        #expect(Bundle.main.localizedInfoDictionary?[key] as? String == plain, "Keep InfoPlist.xcstrings and the build setting identical")
        #expect(!plain.localizedCaseInsensitiveContains("location"))
    }

    @Test func purposeStringsSayWhatTheyAreFor() {
        #expect((info["NSCameraUsageDescription"] as? String)?.contains("Sightings") == true)
        #expect((info["NSMotionUsageDescription"] as? String)?.contains("walking minutes") == true)
        #expect((info["NSPhotoLibraryAddUsageDescription"] as? String)?.contains("Sightings to your photo library") == true)
    }

    /// The default build carries no iCloud entitlement, so it must never create a CloudKit container, which would
    /// stop the app (`Config/iCloud.xcconfig` turns sync on).
    @Test func theDefaultBuildDoesNotTouchICloud() {
        #expect(info["TGCloudKitContainer"] as? String == "")
        #expect(CloudSyncConfiguration.containerIdentifier == nil)
    }

    /// PRIV-03: the privacy manifest ships in the app and declares no tracking and no collected data.
    @Test func privacyManifestDeclaresNothingCollected() throws {
        let url = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let manifest = try #require(PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any])
        #expect(manifest["NSPrivacyTracking"] as? Bool == false)
        #expect((manifest["NSPrivacyTrackingDomains"] as? [Any])?.isEmpty == true)
        #expect((manifest["NSPrivacyCollectedDataTypes"] as? [Any])?.isEmpty == true)
        let reasons = (manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])?.compactMap { $0["NSPrivacyAccessedAPIType"] as? String }
        #expect(reasons == ["NSPrivacyAccessedAPICategoryUserDefaults"])
    }

    /// PLAT-06: no in-app purchase or subscription, so nothing links StoreKit.
    @Test func noPayments() {
        #expect(!Self.linkedLibraries().contains { $0.contains("/StoreKit.framework/") })
    }

    @Test func iPhoneOnly() {
        #expect(info["UIDeviceFamily"] as? [Int] == [1])
        #expect(info["MinimumOSVersion"] as? String == "26.0") // PLAT-02
    }

    /// Reads the load commands of the app's own binaries, so a linked framework is caught even when nothing
    /// calls it yet.
    @Test func linkedFrameworks() throws {
        let linked = Self.linkedLibraries()
        #expect(!linked.isEmpty)
        #expect(linked.contains { $0.contains("CoreMotion.framework") }, "sanity check: the parser sees Core Motion")

        let forbidden = ["CoreLocation", "MapKit", "HealthKit", "WatchConnectivity", "WeatherKit", "CoreLocationUI"]
            // PRIV-05: nothing that could analyse a Sighting's photo or a Lookalike's text.
            + ["Vision", "VisionKit", "CoreML", "NaturalLanguage", "Speech", "SoundAnalysis", "CreateML", "FoundationModels", "Translation"]
        for name in forbidden {
            #expect(!linked.contains { $0.contains("/\(name).framework/") }, "\(name) must not be linked")
        }

        // PLAT-05: nothing outside the OS, apart from Xcode's debug split of the app itself.
        let thirdParty = linked.filter {
            !$0.hasPrefix("/System/Library/") && !$0.hasPrefix("/usr/lib/") && $0 != "@rpath/TouchGrass.debug.dylib"
        }
        #expect(thirdParty.isEmpty, "unexpected libraries: \(thirdParty)")
    }

    static func linkedLibraries() -> Set<String> {
        let executable = (Bundle.main.executablePath.map { URL(filePath: $0).resolvingSymlinksInPath().path }) ?? ""
        var result = Set<String>()
        for index in 0..<_dyld_image_count() {
            guard let cName = _dyld_get_image_name(index), let header = _dyld_get_image_header(index) else { continue }
            let path = URL(filePath: String(cString: cName)).resolvingSymlinksInPath().path
            guard path == executable || path.hasSuffix("/TouchGrass.app/TouchGrass.debug.dylib") else { continue }
            result.formUnion(dylibNames(header))
        }
        return result
    }

    private static func dylibNames(_ header: UnsafePointer<mach_header>) -> [String] {
        let dylibCommands: Set<UInt32> = [0xC, 0x8000_0018, 0x8000_001F, 0x8000_0023, 0x20] // load, weak, reexport, upward, lazy
        let raw = UnsafeRawPointer(header)
        let header64 = raw.load(as: mach_header_64.self)
        var cursor = raw + MemoryLayout<mach_header_64>.size
        var names: [String] = []
        for _ in 0..<header64.ncmds {
            let command = cursor.load(as: load_command.self)
            if dylibCommands.contains(command.cmd) {
                let dylib = cursor.load(as: dylib_command.self)
                names.append(String(cString: (cursor + Int(dylib.dylib.name.offset)).assumingMemoryBound(to: CChar.self)))
            }
            cursor += Int(command.cmdsize)
        }
        return names
    }
}
