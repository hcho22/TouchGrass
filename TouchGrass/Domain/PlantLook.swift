import Foundation

/// Which picture of the Plant to show: the seed, a Growth Stage, its Wilting variant, or one of the ancient tree's
/// seasonal looks (`PLANT-05`, `PLANT-11`).
///
/// Every look has its own image slot in the asset catalog's `Plant` folder, named by `assetName`. The slots hold
/// placeholder art until the project owner's final art replaces it in place (`OQ-34`); docs/plant-art.md lists them.
nonisolated struct PlantLook: Equatable, Hashable, Sendable {
    /// `nil` for the seed (`PLANT-04`).
    var stage: GrowthStage?
    /// The seed never wilts (`OQ-11`).
    var isWilting: Bool
    /// Only the ancient tree has seasonal looks; a Wilting ancient tree has one look in every season.
    var season: PlantSeason?

    init(stage: GrowthStage?, isWilting: Bool, season: PlantSeason? = nil) {
        self.stage = stage
        self.isWilting = stage != nil && isWilting
        self.season = stage == .ancientTree && !self.isWilting ? (season ?? .summer) : nil
    }

    /// The look for `progress` on its current date, with the hemisphere taken from the phone's region setting (`PLANT-05`).
    init(progress: WalkerProgress, hemisphere: Hemisphere) {
        self.init(
            stage: progress.stage,
            isWilting: progress.isWilting,
            season: PlantSeason(month: progress.today.month, hemisphere: hemisphere)
        )
    }

    /// The image slot's name in the asset catalog, such as `Plant/SaplingWilting`.
    var assetName: String {
        guard let stage else { return "Plant/Seed" }
        let base = switch stage {
        case .sprout: "Sprout"
        case .grassTuft: "GrassTuft"
        case .seedling: "Seedling"
        case .sapling: "Sapling"
        case .youngTree: "YoungTree"
        case .tree: "Tree"
        case .floweringTree: "FloweringTree"
        case .ancientTree: "AncientTree"
        }
        if isWilting { return "Plant/\(base)Wilting" }
        if let season { return "Plant/\(base)\(season.assetSuffix)" }
        return "Plant/\(base)"
    }

    /// Every look the app can show, so a test can check that each has its image slot.
    static let all: [PlantLook] = {
        var looks = [PlantLook(stage: nil, isWilting: false)]
        for stage in GrowthStage.allCases where stage != .ancientTree {
            looks.append(PlantLook(stage: stage, isWilting: false))
            looks.append(PlantLook(stage: stage, isWilting: true))
        }
        for season in PlantSeason.allCases {
            looks.append(PlantLook(stage: .ancientTree, isWilting: false, season: season))
        }
        looks.append(PlantLook(stage: .ancientTree, isWilting: true))
        return looks
    }()
}

/// The calendar season, for the ancient tree's seasonal looks (`PLANT-05`, `OQ-27`).
nonisolated enum PlantSeason: String, CaseIterable, Sendable {
    case spring
    case summer
    case autumn
    case winter

    /// Meteorological seasons by calendar month: March to May is spring in the Northern Hemisphere and autumn in the
    /// Southern, and so on. Location is never used (ADR 0001).
    init(month: Int, hemisphere: Hemisphere) {
        let northern: PlantSeason = switch month {
        case 3...5: .spring
        case 6...8: .summer
        case 9...11: .autumn
        default: .winter
        }
        self = hemisphere == .northern ? northern : northern.opposite
    }

    var opposite: PlantSeason {
        switch self {
        case .spring: .autumn
        case .summer: .winter
        case .autumn: .spring
        case .winter: .summer
        }
    }

    var assetSuffix: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}

/// The hemisphere implied by the phone's region setting, never by location (`PLANT-05`, `OQ-27`).
nonisolated enum Hemisphere: Sendable {
    case northern
    case southern

    /// Regions that lie wholly or mostly south of the equator. Every other region, and no region at all, falls back to
    /// the Northern Hemisphere (`OQ-27`).
    static let southernRegions: Set<String> = [
        "AO", "AR", "AU", "BI", "BO", "BR", "BV", "BW", "CK", "CL", "CX", "CC", "FJ", "FK", "GS", "HM", "ID", "IO", "KM",
        "LS", "MG", "MU", "MW", "MZ", "NA", "NC", "NF", "NR", "NU", "NZ", "PE", "PF", "PG", "PN", "PY", "RE", "RW", "SB",
        "SC", "SH", "SZ", "TF", "TK", "TL", "TO", "TV", "TZ", "UY", "VU", "WF", "WS", "YT", "ZA", "ZM", "ZW", "AQ",
    ]

    init(regionCode: String?) {
        self = regionCode.map { Self.southernRegions.contains($0.uppercased()) } == true ? .southern : .northern
    }

    /// The phone's region setting right now.
    static var current: Hemisphere {
        Hemisphere(regionCode: Locale.current.region?.identifier)
    }
}
