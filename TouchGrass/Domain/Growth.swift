import Foundation

/// One of the Plant's ordered sizes, from sprout to ancient tree (`PLANT-03`).
///
/// The seed the Plant starts as is not a Growth Stage (`PLANT-04`, `OQ-11`); a Plant with no Growth has no stage.
nonisolated enum GrowthStage: Int, CaseIterable, Comparable, Sendable, Codable {
    case sprout
    case grassTuft
    case seedling
    case sapling
    case youngTree
    case tree
    case floweringTree
    case ancientTree

    static func < (lhs: GrowthStage, rhs: GrowthStage) -> Bool { lhs.rawValue < rhs.rawValue }

    /// The Growth at which this stage starts (`PLANT-03`).
    var threshold: Int { GrowthRules.threshold(of: self) }

    /// The stage after this one, or `nil` for the ancient tree, after which Growth brings only cosmetic changes
    /// (`PLANT-05`).
    var next: GrowthStage? { GrowthStage(rawValue: rawValue + 1) }
}

/// The rules of Growth: how much Growth each Growth Stage starts at, and what a Streak break costs (section 6.7).
nonisolated enum GrowthRules {
    /// The Growth at which each Growth Stage starts, in order (`PLANT-03`).
    ///
    /// These thresholds are the one place to tune them. Their front-loaded shape is fixed: the first stages come
    /// within days, the last after a year, and `GrowthTests` checks that every stage starts later than the one before.
    static let stageThresholds: [(stage: GrowthStage, startsAt: Int)] = [
        (.sprout, 1),
        (.grassTuft, 3),
        (.seedling, 7),
        (.sapling, 14),
        (.youngTree, 30),
        (.tree, 60),
        (.floweringTree, 100),
        (.ancientTree, 365),
    ]

    static func threshold(of stage: GrowthStage) -> Int {
        stageThresholds.first { $0.stage == stage }?.startsAt ?? .max
    }

    /// The Growth Stage for an amount of Growth, or `nil` for the seed, before any Growth (`PLANT-04`).
    static func stage(for growth: Int) -> GrowthStage? {
        stageThresholds.last { growth >= $0.startsAt }?.stage
    }

    /// The Growth a Streak break leaves: back to the start of the current Growth Stage, never below 1, so the Plant
    /// never loses a whole Growth Stage (`PLANT-07`, `OQ-12`).
    ///
    /// Growth already at its stage's threshold costs nothing (`PLANT-08`, `OQ-13`).
    static func growthAfterBreak(_ growth: Int) -> Int {
        guard let stage = stage(for: growth) else { return growth }
        return max(1, stage.threshold)
    }

    /// How much more Growth reaches the next Growth Stage, or `nil` at the ancient tree (`PLANT-10`).
    static func growthToNextStage(from growth: Int) -> Int? {
        let next: GrowthStage? = if let stage = stage(for: growth) { stage.next } else { .sprout }
        guard let next else { return nil }
        return max(0, next.threshold - growth)
    }

    /// How far the Plant has come from the start of its Growth Stage towards the next one, from 0 to 1.
    static func fractionToNextStage(from growth: Int) -> Double? {
        guard let stage = stage(for: growth) else { return 0 }
        guard let next = stage.next else { return nil }
        let span = Double(next.threshold - stage.threshold)
        return span > 0 ? min(1, max(0, Double(growth - stage.threshold) / span)) : 1
    }
}
