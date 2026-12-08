import Foundation

/// The rules of the Plant's name (`PLANT-01`, `ONB-02`, `OQ-26`).
nonisolated enum PlantName {
    /// The longest name, in characters as a person counts them, so an emoji is one.
    static let maxLength = 24

    /// What the name field may hold while the Walker types: anything at all, cut at the length limit.
    static func capped(_ text: String) -> String {
        text.count > maxLength ? String(text.prefix(maxLength)) : text
    }

    /// The name as stored: trimmed of leading and trailing whitespace, or `nil` when that leaves fewer than 1 or more
    /// than 24 characters, which is not a valid name.
    static func normalized(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...maxLength).contains(trimmed.count) else { return nil }
        return trimmed
    }

    static func isValid(_ text: String) -> Bool { normalized(text) != nil }

    /// Whether what the Walker typed matches the Plant's name, which "Delete all data" asks for before deleting
    /// anything (`SET-05`). Surrounding spaces and the difference between capital and small letters do not matter.
    static func confirms(_ typed: String, name: String) -> Bool {
        let typed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return !name.isEmpty && typed.compare(name, options: [.caseInsensitive], locale: nil) == .orderedSame
    }
}
