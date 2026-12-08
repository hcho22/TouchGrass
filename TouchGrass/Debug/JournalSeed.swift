#if DEBUG
import Foundation
import UIKit

/// Fills an empty Journal with a few weeks of Walks and Sightings, so the calendar, the day view, and the Sighting
/// detail screen can be seen and tested in the simulator (`-TGSeedJournal YES`).
///
/// The dates are relative to the app clock's current date: Walked days with and without Lookalikes, a date with
/// only an Unfinished Walk, a Walked day whose Sightings were all deleted, a date with two Completed Walks and a
/// picked Favourite Sighting, a Walk that crossed midnight, and a few Walked days the month before.
enum JournalSeed {
    private struct SeedWalk {
        var daysAgo: Int
        var hour: Int
        var minute: Int
        var walkingMinutes: Double
        var sightings: [(minutesIn: Double, lookalike: String, symbol: String)]
        var completed: Bool { walkingMinutes >= 10 && !sightings.isEmpty }
    }

    private static let walks: [SeedWalk] = [
        SeedWalk(daysAgo: 1, hour: 12, minute: 10, walkingMinutes: 14, sightings: [
            (3, "grumpy penguin", "bird.fill"), (7, "a dragon taking a nap 🐉", "flame.fill"), (11, "", "leaf.fill"),
        ]),
        SeedWalk(daysAgo: 2, hour: 17, minute: 40, walkingMinutes: 12, sightings: [(5, "a sheep made of cloud", "cloud.fill")]),
        SeedWalk(daysAgo: 3, hour: 8, minute: 5, walkingMinutes: 4, sightings: [(2, "", "drop.fill")]),
        SeedWalk(daysAgo: 4, hour: 13, minute: 0, walkingMinutes: 11, sightings: [(6, "tiny tortoise", "tortoise.fill")]),
        SeedWalk(daysAgo: 4, hour: 19, minute: 30, walkingMinutes: 6, sightings: [(3, "", "sparkles")]),
        // Its only Sighting was deleted: still a Walked day, shown with the leaf placeholder.
        SeedWalk(daysAgo: 6, hour: 12, minute: 30, walkingMinutes: 13, sightings: [(4, "-deleted-", "hare.fill")]),
        SeedWalk(daysAgo: 8, hour: 7, minute: 45, walkingMinutes: 10.5, sightings: [(3, "a very serious snail", "ant.fill")]),
        SeedWalk(daysAgo: 8, hour: 18, minute: 15, walkingMinutes: 16, sightings: [(9, "moon wearing a hat", "moon.stars.fill")]),
        // Started before midnight, completed after it: the earlier date is the Walked day (`DAY-03`).
        SeedWalk(daysAgo: 10, hour: 23, minute: 52, walkingMinutes: 15, sightings: [(12, "midnight owl", "bird.fill")]),
        SeedWalk(daysAgo: 25, hour: 12, minute: 0, walkingMinutes: 12, sightings: [(4, "", "leaf.fill")]),
        SeedWalk(daysAgo: 28, hour: 16, minute: 20, walkingMinutes: 18, sightings: [(8, "fox in a hurry", "hare.fill")]),
        SeedWalk(daysAgo: 33, hour: 9, minute: 10, walkingMinutes: 10, sightings: [(6, "rain cloud with feelings", "cloud.rain.fill")]),
    ]

    static func fill(store: WalkStore, photos: SightingPhotoStore, now: Date, timeZone: TimeZone = .current) {
        // Only an empty Journal is filled; a Plant named by onboarding is fine.
        guard (try? store.allWalks().isEmpty) == true, (try? store.allSightings().isEmpty) == true else { return }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let today = calendar.startOfDay(for: now)
        var index = 0
        var deleted: [Sighting] = []
        var favourite: (Sighting, LocalDate)?
        for seed in walks {
            guard let day = calendar.date(byAdding: .day, value: -seed.daysAgo, to: today),
                  let start = calendar.date(bySettingHour: seed.hour, minute: seed.minute, second: 0, of: day) else { continue }
            let walk = Walk(startTime: start, timeZone: timeZone)
            walk.endTime = start.addingTimeInterval(seed.walkingMinutes * 60 + 60)
            walk.endReasonRawValue = WalkEndReason.finished.rawValue
            walk.walkingSeconds = seed.walkingMinutes * 60
            walk.outcomeRawValue = (seed.completed ? WalkOutcome.completed : .unfinished).rawValue
            if seed.completed { walk.barMetAt = start.addingTimeInterval(10 * 60) }
            store.insert(walk)
            for sightingSeed in seed.sightings {
                index += 1
                let id = UUID()
                guard let fileName = try? photos.save(photo(symbol: sightingSeed.symbol, index: index), id: id) else { continue }
                let sighting = Sighting(id: id, walkID: walk.id, capturedAt: start.addingTimeInterval(sightingSeed.minutesIn * 60), photoFileName: fileName)
                if sightingSeed.lookalike == "-deleted-" {
                    deleted.append(sighting)
                } else if !sightingSeed.lookalike.isEmpty {
                    sighting.lookalike = sightingSeed.lookalike
                    sighting.lookalikeEditedAt = sighting.capturedAt
                }
                store.insert(sighting)
                if sightingSeed.lookalike == "moon wearing a hat", let date = walk.localStartDate { favourite = (sighting, date) }
            }
        }
        try? store.commit()
        if let (sighting, date) = favourite { try? store.chooseFavourite(sighting, on: date, at: now) }
        for sighting in deleted {
            let fileName = sighting.photoFileName
            try? store.delete(sighting)
            try? photos.delete(fileName: fileName)
        }
    }

    /// A playful stand-in photo: a soft gradient with a white symbol, different for every Sighting.
    private static func photo(symbol: String, index: Int) -> Data {
        let size = CGSize(width: 900, height: 1200)
        let hue = CGFloat((index * 53 + 90) % 360) / 360
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            let colors = [
                UIColor(hue: hue, saturation: 0.35, brightness: 0.92, alpha: 1).cgColor,
                UIColor(hue: (hue + 0.1).truncatingRemainder(dividingBy: 1), saturation: 0.65, brightness: 0.6, alpha: 1).cgColor,
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            }
            let configuration = UIImage.SymbolConfiguration(pointSize: 360, weight: .regular)
            if let glyph = UIImage(systemName: symbol, withConfiguration: configuration)?.withTintColor(.white.withAlphaComponent(0.9), renderingMode: .alwaysOriginal) {
                let origin = CGPoint(x: (size.width - glyph.size.width) / 2, y: (size.height - glyph.size.height) / 2)
                glyph.draw(at: origin)
            }
        }
        return image.heicData() ?? image.jpegData(compressionQuality: 0.85) ?? Data()
    }
}
#endif
