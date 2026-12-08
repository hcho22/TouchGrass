import Foundation
import Testing
import UIKit
@testable import TouchGrass

/// The Plant's looks and their image slots (M4-T4, `PLANT-05`, `PLANT-11`, `OQ-34`).
@Suite("Plant looks")
struct PlantLookTests {
    static let plantFolder = StringCatalogTests.appSources.appending(path: "Resources/Assets.xcassets/Plant")

    @Test func everyLookHasItsOwnImageSlotThatRenders() throws {
        let names = PlantLook.all.map(\.assetName)
        // The seed, 7 Growth Stages and their Wilting variants, and the ancient tree's 4 seasons and Wilting variant.
        #expect(names.count == 20)
        #expect(Set(names).count == names.count)
        for name in names {
            #expect(UIImage(named: name) != nil, "\(name) does not load")
        }
    }

    @Test func theCatalogHoldsExactlyTheDocumentedSlots() throws {
        let slots = try FileManager.default.contentsOfDirectory(atPath: Self.plantFolder.path)
            .filter { $0.hasSuffix(".imageset") }
            .map { "Plant/" + $0.replacingOccurrences(of: ".imageset", with: "") }
        #expect(Set(slots) == Set(PlantLook.all.map(\.assetName)))
        let handoff = try String(contentsOf: StringCatalogTests.repository.appending(path: "docs/plant-art.md"), encoding: .utf8)
        for slot in slots {
            #expect(handoff.contains("`\(slot.replacingOccurrences(of: "Plant/", with: ""))`"), "docs/plant-art.md does not list \(slot)")
        }
    }

    @Test func theSeedNeverWiltsAndOnlyTheAncientTreeHasSeasons() {
        #expect(PlantLook(stage: nil, isWilting: true).assetName == "Plant/Seed")
        #expect(PlantLook(stage: .sapling, isWilting: false, season: .winter).assetName == "Plant/Sapling")
        #expect(PlantLook(stage: .sapling, isWilting: true).assetName == "Plant/SaplingWilting")
        #expect(PlantLook(stage: .ancientTree, isWilting: false, season: .autumn).assetName == "Plant/AncientTreeAutumn")
        #expect(PlantLook(stage: .ancientTree, isWilting: true, season: .autumn).assetName == "Plant/AncientTreeWilting")
    }

    @Test func seasonsFollowTheMonthAndTheHemisphere() {
        let north = (1...12).map { PlantSeason(month: $0, hemisphere: .northern) }
        #expect(north == [.winter, .winter, .spring, .spring, .spring, .summer, .summer, .summer, .autumn, .autumn, .autumn, .winter])
        let south = (1...12).map { PlantSeason(month: $0, hemisphere: .southern) }
        #expect(south == [.summer, .summer, .autumn, .autumn, .autumn, .winter, .winter, .winter, .spring, .spring, .spring, .summer])
    }

    @Test func theHemisphereComesFromTheRegionSettingWithTheNorthAsFallback() {
        #expect(Hemisphere(regionCode: "AU") == .southern)
        #expect(Hemisphere(regionCode: "nz") == .southern)
        #expect(Hemisphere(regionCode: "ZA") == .southern)
        #expect(Hemisphere(regionCode: "GB") == .northern)
        #expect(Hemisphere(regionCode: "US") == .northern)
        #expect(Hemisphere(regionCode: "001") == .northern)
        #expect(Hemisphere(regionCode: nil) == .northern)
    }

    @Test func aLookFromProgressAfterTheAncientTreeStageIsSeasonal() {
        let walks = ProgressRecords.walks(from: "2025-11-01", days: 400)
        let progress = ProgressRecords.evaluate(walks, now: ProgressRecords.at("2026-12-05", "18:00"))
        #expect(progress.stage == .ancientTree)
        #expect(PlantLook(progress: progress, hemisphere: .northern).assetName == "Plant/AncientTreeWinter")
        #expect(PlantLook(progress: progress, hemisphere: .southern).assetName == "Plant/AncientTreeSummer")
    }

    @Test func thePlantsVoiceOverDescriptionSaysItsNameStageAndWilting() {
        #expect(L10n.Plant.accessibility(name: "Fern", look: PlantLook(stage: .sapling, isWilting: false)) == "Fern, sapling")
        #expect(L10n.Plant.accessibility(name: "Fern", look: PlantLook(stage: .sapling, isWilting: true)) == "Fern, sapling, Wilting")
        #expect(L10n.Plant.accessibility(name: nil, look: PlantLook(stage: nil, isWilting: false)) == "Your Plant, seed")
    }
}
