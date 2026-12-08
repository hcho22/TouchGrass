import Foundation

/// Which undone Streak Freezes this iPhone still has to tell the Walker about (`SYNC-06`, `OQ-38`).
///
/// The Walker is told about a date only when this iPhone showed it as covered before a merge undid its Streak
/// Freeze: a spend that was never shown here as covering anything needs no news. What this iPhone has shown is a fact
/// about this device, so it stays in its settings and does not sync.
struct StreakFreezeNotices {
    static let shownKey = "TGStreakFreezesShownCovering"
    static let dismissedKey = "TGStreakFreezeNoticesDismissed"

    let defaults: UserDefaults

    /// Remembers every spend that covers its date in `progress`.
    func noteCovering(_ progress: WalkerProgress) {
        let covering = progress.spendOutcomes.filter { $0.value == .covering }.map(\.key.uuidString)
        let shown = Set(defaults.stringArray(forKey: Self.shownKey) ?? [])
        guard !shown.isSuperset(of: covering) else { return }
        defaults.set(Array(shown.union(covering)).sorted(), forKey: Self.shownKey)
    }

    func notices(_ progress: WalkerProgress) -> [(spendID: UUID, date: LocalDate)] {
        let shown = Set(defaults.stringArray(forKey: Self.shownKey) ?? [])
        let dismissed = Set(defaults.stringArray(forKey: Self.dismissedKey) ?? [])
        return progress.undoneSpends
            .filter { shown.contains($0.key.uuidString) && !dismissed.contains($0.key.uuidString) }
            .map { ($0.key, $0.value) }
    }

    func dismiss(_ spendID: UUID) {
        var dismissed = defaults.stringArray(forKey: Self.dismissedKey) ?? []
        dismissed.append(spendID.uuidString)
        defaults.set(dismissed, forKey: Self.dismissedKey)
    }

    /// Forgets what this iPhone has shown, after the Walker deleted all data (`SET-05`).
    func forgetAll() {
        defaults.removeObject(forKey: Self.shownKey)
        defaults.removeObject(forKey: Self.dismissedKey)
    }
}
