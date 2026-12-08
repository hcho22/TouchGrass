import Foundation
import Testing
@testable import TouchGrass

/// All Walker-facing copy lives in one string catalog (`VOICE-04`) and follows the glossary (section 1).
@Suite("String catalog")
struct StringCatalogTests {
    static let repository = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    static let appSources = repository.appending(path: "TouchGrass")

    static func catalog(_ name: String) throws -> [String: Any] {
        let url = appSources.appending(path: "Resources/\(name).xcstrings")
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        return try #require(json?["strings"] as? [String: Any])
    }

    /// Every English value in a catalog, plural variants included.
    static func englishValues(_ strings: [String: Any]) -> [String: [String]] {
        func values(_ node: Any) -> [String] {
            guard let dict = node as? [String: Any] else { return [] }
            if let unit = dict["stringUnit"] as? [String: Any], let value = unit["value"] as? String { return [value] }
            return dict.values.flatMap(values)
        }
        return strings.mapValues { entry in
            let en = ((entry as? [String: Any])?["localizations"] as? [String: Any])?["en"] ?? [:]
            return values(en)
        }
    }

    static func swiftSources() throws -> [(path: String, text: String)] {
        let enumerator = FileManager.default.enumerator(at: appSources, includingPropertiesForKeys: nil)
        var files: [(String, String)] = []
        while let url = enumerator?.nextObject() as? URL {
            guard url.pathExtension == "swift" else { continue }
            files.append((url.path.replacingOccurrences(of: appSources.path + "/", with: ""), try String(contentsOf: url, encoding: .utf8)))
        }
        return files
    }

    static func usedKeys() throws -> Set<String> {
        let pattern = try NSRegularExpression(pattern: #"(?:tr|format)\(\s*"([a-zA-Z0-9.]+)""#)
        var keys = Set<String>()
        for file in try swiftSources() {
            let range = NSRange(file.text.startIndex..., in: file.text)
            for match in pattern.matches(in: file.text, range: range) {
                if let keyRange = Range(match.range(at: 1), in: file.text) { keys.insert(String(file.text[keyRange])) }
            }
        }
        return keys
    }

    @Test func everyUsedKeyIsInTheCatalogAndNoneIsUnused() throws {
        let catalogKeys = Set(try Self.catalog("Localizable").keys)
        let used = try Self.usedKeys()
        #expect(used.subtracting(catalogKeys).isEmpty, "missing from catalog: \(used.subtracting(catalogKeys).sorted())")
        #expect(catalogKeys.subtracting(used).isEmpty, "unused in catalog: \(catalogKeys.subtracting(used).sorted())")
    }

    @Test func everyKeyIsCompiledIntoTheApp() throws {
        for key in try Self.catalog("Localizable").keys {
            #expect(Bundle.main.localizedString(forKey: key, value: "__missing__", table: nil) != "__missing__", "\(key)")
        }
    }

    @Test func viewsHoldNoCopyLiterals() throws {
        let pattern = try NSRegularExpression(
            pattern: #"\b(Text|Button|Label|Toggle|TextField|navigationTitle|accessibilityLabel|accessibilityHint|alert|confirmationDialog)\(\s*"|Text\(verbatim:"#
        )
        for file in try Self.swiftSources() where !file.path.hasPrefix("Debug/") {
            let lines = file.text.components(separatedBy: .newlines)
            var inDebugBlock = false
            for (number, line) in lines.enumerated() {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("#if DEBUG") { inDebugBlock = true }
                if trimmed.hasPrefix("#endif") { inDebugBlock = false }
                guard !inDebugBlock else { continue }
                let found = pattern.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil
                #expect(!found, "copy literal in \(file.path):\(number + 1): \(trimmed)")
            }
        }
    }

    /// Words the glossary lists under "Avoid" that would be easy to slip into copy.
    static let avoided = [
        "session", "workout", "activity", "successful walk", "valid walk", "failed walk", "partial walk",
        "abandoned walk", "manual walk", "unverified walk", "trust mode", "user", "users", "player", "member",
        "active day", "check-in", "snap", "spotting", "proof photo", "object", "target", "caption", "guess",
        "highlight", "chain", "best streak", "high score", "grace day", "gallery", "feed", "history", "mascot",
        "avatar", "garden", "xp", "points", "evolution", "dying", "damage",
    ]

    @Test(arguments: ["Localizable", "InfoPlist"])
    func copyFollowsTheGlossaryAndHouseStyle(catalogName: String) throws {
        for (key, values) in Self.englishValues(try Self.catalog(catalogName)) {
            for value in values {
                let lower = value.lowercased()
                for word in Self.avoided {
                    let regex = try NSRegularExpression(pattern: "\\b\(NSRegularExpression.escapedPattern(for: word))\\b")
                    #expect(regex.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)) == nil, "\(key) uses \"\(word)\"")
                }
                #expect(!value.contains("\u{2014}"), "\(key) uses an em dash")
                // Glossary terms are capitalised in copy: "a Walk", never "a walk"; the verb ("when you walk") is fine.
                for pattern in [#"\b(a|an|the|this|that|your|each|every|another|one|no) walks?\b"#, #"\bsightings?\b"#, #"\bjournal\b"#, #"\bwalkers?\b"#] {
                    let regex = try NSRegularExpression(pattern: pattern)
                    #expect(regex.firstMatch(in: value, range: NSRange(value.startIndex..., in: value)) == nil, "\(key) has a lowercase glossary term: \(pattern)")
                }
            }
        }
    }

    /// An Honour Walk counts elapsed minutes, and its Walker may get around in a wheelchair, so its copy never talks
    /// about walking (`HON-06`, `VOICE-02`, M6-T2).
    @Test func honourWalkCopyNeverMentionsWalking() throws {
        let honour = Self.englishValues(try Self.catalog("Localizable")).filter { $0.key.contains(".honour.") }
        #expect(honour.count >= 6)
        for (key, values) in honour {
            for value in values {
                #expect(!value.lowercased().contains("walking"), "\(key) mentions walking: \(value)")
            }
        }
    }

    @Test func pluralsResolve() {
        #expect(L10n.Walk.sightings(0) == "No Sightings yet")
        #expect(L10n.Walk.sightings(1) == "1 Sighting")
        #expect(L10n.Walk.sightings(3) == "3 Sightings")
        #expect(L10n.Walk.confirmMessage(.walkingMinutes(1)) == "You still need 1 more walking minute for a Completed Walk.")
        #expect(L10n.Walk.confirmMessage(.walkingMinutesAndSighting(6)) == "You still need 6 more walking minutes and a Sighting for a Completed Walk.")
        #expect(L10n.Finish.shortBody(minutes: 6).hasPrefix("You got 6 of 10 walking minutes in."))
    }
}
