import Foundation

/// The Walker's free-text Lookalike for a Sighting, which is never judged (ADR 0002, `SIGHT-09`).
nonisolated enum Lookalike {
    /// The longest Lookalike, in characters as a person counts them, so an emoji is one (`SIGHT-08`, `OQ-19`).
    static let maxLength = 80

    /// What the field may hold while the Walker types: anything at all, cut at the length limit.
    static func capped(_ text: String) -> String {
        text.count > maxLength ? String(text.prefix(maxLength)) : text
    }

    /// The Lookalike as stored: trimmed of leading and trailing whitespace and at most 80 characters,
    /// empty when cleared (`SIGHT-08`).
    static func normalized(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxLength))
    }
}
