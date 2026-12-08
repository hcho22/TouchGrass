import CoreMotion
import Foundation
import Testing
@testable import TouchGrass

/// Starting, rebuilding, finishing, and ending Walks, with on-device storage (M1-T3, M1-T4, M1-T5).
@Suite("Walk lifecycle", .serialized)
struct WalkLifecycleTests {
    // MARK: Starting

    @Test func onlyOneWalkAtATime() throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        #expect(h.controller.activeWalk != nil)
        #expect(h.controller.startReadiness == .walkInProgress) // WALK-02: Home offers no Start
        #expect(throws: WalkStoreError.walkAlreadyInProgress) { try h.controller.startWalk() }
        #expect(throws: WalkStoreError.walkAlreadyInProgress) { _ = try h.store.startWalk(at: h.clock.now, timeZone: .current) }
        #expect(try h.store.allWalks().count == 1)
    }

    @Test func storedWalkRecordHasEveryField() async throws {
        let h = try LifecycleHarness(timeZone: TimeZone(identifier: "Pacific/Auckland")!)
        try h.controller.startWalk()
        let walk = try #require(h.controller.activeWalk)
        // DATA-02, DAY-02: noon UTC on 1 December is already 2 December in Auckland.
        #expect(walk.startTime == LifecycleHarness.start)
        #expect(walk.startTimeZoneIdentifier == "Pacific/Auckland")
        #expect(walk.startDate == "2026-12-02")
        #expect(walk.createdAt == LifecycleHarness.start)
        #expect(walk.isHonourWalk == false)
        #expect(walk.endTime == nil && walk.outcome == nil && walk.endReason == nil)

        h.script([(.walking, 4), (.stationary, 1)])
        h.clock.advance(minutes: 5)
        await h.controller.finish()

        let stored = try #require(try h.store.walk(id: walk.id))
        #expect(stored.endTime == h.at(minutes: 5))
        #expect(stored.endReason == .finished)
        #expect(stored.walkingSeconds == 240)
        #expect(stored.outcome == .unfinished)
        #expect(stored.startDate == "2026-12-02") // never recomputed
    }

    // MARK: Counting and rebuilding

    @Test func rebuildCountsTheWholeWalkFromStoredRecords() async throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        h.script([(.walking, 6), (.stationary, 1), (.walking, 6)])
        h.clock.advance(minutes: 9)
        await h.controller.rebuild()
        #expect(h.controller.progress.walkingMinutes == 8)
        #expect(h.controller.countingState == .counting)
        // WALK-14: every read covers the Walk from (before) its start.
        let query = try #require(h.motion.queries.last)
        #expect(query.start <= LifecycleHarness.start)
        #expect(query.end == h.at(minutes: 9))
    }

    @Test func walkingBeforeStartNeverCounts() async throws {
        let h = try LifecycleHarness()
        h.script([(.walking, 13), (.stationary, 10)], from: -10) // walking since 10 minutes before Start
        try h.controller.startWalk()
        h.clock.advance(minutes: 4)
        await h.controller.rebuild()
        #expect(h.controller.progress.walkingSeconds == 180) // WALK-01: only the 3 minutes after Start
    }

    @Test func aWalkThatEndedItselfWhileAwayShowsItsOutcome() async throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        h.script([(.walking, 6), (.stationary, 60)])
        h.clock.advance(minutes: 40) // the phone was locked and the app suspended
        await h.controller.rebuild()

        let finished = try #require(h.controller.finishedWalk)
        #expect(h.controller.activeWalk == nil)
        #expect(finished.result == .unfinishedShortOfWalking)
        #expect(finished.endReason == .noWalkingMotion)
        #expect(finished.endTime == h.at(minutes: 6)) // OQ-03: the last walking motion, not the idle tail
        #expect(finished.walkingSeconds == 360)
        let stored = try #require(try h.store.walk(id: finished.id))
        #expect(stored.outcome == .unfinished && stored.endReason == .noWalkingMotion)
    }

    @Test func standingStillWithSightingsStillEndsTheWalk() async throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        h.script([(.walking, 3), (.stationary, 30)])
        h.clock.advance(minutes: 5)
        try await h.controller.addSighting(photo: samplePhotoData(), capturedAt: h.clock.now)
        h.clock.advance(minutes: 3.5)
        await h.controller.rebuild()
        // OQ-02: the Sighting at 5 minutes did not restart the idle clock that started at 3 minutes.
        let finished = try #require(h.controller.finishedWalk)
        #expect(finished.endTime == h.at(minutes: 5))
        #expect(finished.sightingCount == 1)
    }

    @Test func unreadableRecordsHoldTheWalkInsteadOfEndingIt() async throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        h.script([(.walking, 4)])
        h.clock.advance(minutes: 4)
        await h.controller.rebuild()
        h.controller.sceneDidLeaveForeground() // saves the snapshot
        h.motion.failReads = true
        h.clock.advance(minutes: 30)
        await h.controller.rebuild()
        #expect(h.controller.activeWalk != nil)
        #expect(h.controller.countingState == .unavailable)
        #expect(h.controller.progress.walkingSeconds == 240)
        await h.controller.finish()
        #expect(h.controller.finishedWalk?.walkingSeconds == 240)
    }

    // MARK: Finishing and outcomes

    @Test func finishBeforeTheBarStatesWhatIsMissing() async throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        h.script([(.walking, 30)])
        h.clock.advance(minutes: 4)
        await h.controller.rebuild()
        #expect(h.controller.missingForCompletion == .walkingMinutesAndSighting(6))
        try await h.controller.addSighting(photo: samplePhotoData(), capturedAt: h.clock.now)
        #expect(h.controller.missingForCompletion == .walkingMinutes(6))
        await h.controller.finish()
        #expect(h.controller.finishedWalk?.result == .unfinishedShortOfWalking)
    }

    @Test func aCompletedWalkKeepsGoingUntilFinish() async throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        h.script([(.walking, 30)])
        h.clock.advance(minutes: 2)
        try await h.controller.addSighting(photo: samplePhotoData(), capturedAt: h.clock.now)
        h.clock.advance(minutes: 10)
        await h.controller.rebuild()
        #expect(h.controller.isBarMet)
        #expect(h.controller.missingForCompletion == nil) // WALK-08: no confirmation needed
        #expect(h.controller.activeWalk?.barMetAt == h.at(minutes: 12))
        h.clock.advance(minutes: 6)
        await h.controller.rebuild()
        #expect(h.controller.activeWalk != nil) // WALK-07
        #expect(h.controller.progress.walkingMinutes == 18)
        await h.controller.finish()
        #expect(h.controller.finishedWalk?.result == .completed)
        #expect(abs((h.controller.finishedWalk?.walkingSeconds ?? 0) - 18 * 60) < 0.001)
    }

    @Test func enoughWalkingWithoutASightingIsUnfinished() async throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        h.script([(.walking, 12), (.stationary, 60)])
        h.clock.advance(minutes: 20)
        await h.controller.rebuild()
        #expect(h.controller.finishedWalk?.result == .unfinishedWithoutSighting) // WALK-11
    }

    @Test func aWalkThatMetTheBarIsCompletedAfterAForceQuit() async throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        h.script([(.walking, 12), (.stationary, 60)])
        h.clock.advance(minutes: 1)
        try await h.controller.addSighting(photo: samplePhotoData(), capturedAt: h.clock.now)
        h.clock.advance(minutes: 10)
        await h.controller.rebuild()
        #expect(h.controller.isBarMet)

        try h.relaunch() // force-quit, then the app opens again 30 minutes later
        #expect(h.controller.activeWalk != nil)
        h.clock.advance(minutes: 30)
        await h.controller.rebuild()
        let finished = try #require(h.controller.finishedWalk)
        #expect(finished.result == .completed) // WALK-09
        #expect(finished.endReason == .noWalkingMotion)
        #expect(finished.endTime == h.at(minutes: 12))
    }

    @Test func aWalkRebuildsAfterAForceQuitEvenIfTheBarWasNeverSeen() async throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        try await h.controller.addSighting(photo: samplePhotoData(), capturedAt: h.at(minutes: 0.5))
        h.script([(.walking, 6), (.stationary, 1), (.walking, 6), (.stationary, 60)])
        try h.relaunch() // terminated at once; the Walker walked with the phone locked
        h.clock.advance(minutes: 25)
        await h.controller.rebuild()
        #expect(h.controller.finishedWalk?.result == .completed)
        #expect(abs((h.controller.finishedWalk?.walkingSeconds ?? 0) - 12 * 60) < 0.001)
    }

    @Test func deletingTheOnlySightingAfterTheBarKeepsTheWalkCompleted() async throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        h.script([(.walking, 30)])
        let sighting = try await h.controller.addSighting(photo: samplePhotoData(), capturedAt: h.clock.now)
        h.clock.advance(minutes: 11)
        await h.controller.rebuild()
        try h.controller.deleteSighting(sighting)
        #expect(h.controller.isBarMet)
        await h.controller.finish()
        #expect(h.controller.finishedWalk?.result == .completed)
    }

    @Test func minutesNeverAddUpAcrossWalks() async throws {
        let h = try LifecycleHarness()
        for _ in 0..<2 {
            try h.controller.startWalk()
            let walkStart = h.clock.now
            try await h.controller.addSighting(photo: samplePhotoData(), capturedAt: walkStart)
            h.motion.storedRecords = [
                MotionRecord(start: walkStart, kinds: .walking, confidence: .high),
                MotionRecord(start: walkStart.addingTimeInterval(360), kinds: .stationary, confidence: .high),
            ]
            h.clock.advance(minutes: 6)
            await h.controller.finish()
            #expect(h.controller.finishedWalk?.result == .unfinishedShortOfWalking)
            h.controller.acknowledgeFinish()
            h.clock.advance(minutes: 10)
        }
        #expect(try h.store.walkedDays().isEmpty) // WALK-12: 12 minutes over two Walks is no Walked day

        try h.controller.startWalk()
        let walkStart = h.clock.now
        try await h.controller.addSighting(photo: samplePhotoData(), capturedAt: walkStart)
        h.motion.storedRecords = [MotionRecord(start: walkStart, kinds: .walking, confidence: .high)]
        h.clock.advance(minutes: 10)
        await h.controller.finish()
        #expect(try h.store.walkedDays() == [LocalDate(year: 2026, month: 12, day: 1)])
    }

    // MARK: Persistence

    @Test func anEndedWalkSurvivesTerminationAndShowsItsFinishScreenOnce() async throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        h.script([(.walking, 5)])
        h.clock.advance(minutes: 5)
        await h.controller.finish()
        let id = try #require(h.controller.finishedWalk?.id)

        try h.relaunch() // REL-02
        #expect(h.controller.finishedWalk?.id == id)
        #expect(h.controller.finishedWalk?.result == .unfinishedShortOfWalking)
        #expect(try h.store.walk(id: id)?.outcome == .unfinished)
        h.controller.acknowledgeFinish()

        try h.relaunch()
        #expect(h.controller.finishedWalk == nil)
        #expect(try h.store.allWalks().count == 1)
        #expect(h.controller.activeWalk == nil)
    }

    @Test func theOutcomeNeverChangesAfterTheWalkEnds() async throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        let walk = try #require(h.controller.activeWalk)
        h.script([(.walking, 3)])
        h.clock.advance(minutes: 3)
        await h.controller.finish()
        #expect(throws: WalkStoreError.walkAlreadyEnded) {
            try h.store.end(walk, at: h.clock.now, reason: .finished, walkingSeconds: 900, outcome: .completed)
        }
        #expect(try h.store.walk(id: walk.id)?.outcome == .unfinished)
    }

    // MARK: Sightings

    @Test func sightingsAreStoredWithTheirWalkBeforeTheyAreShown() async throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        let walkID = try #require(h.controller.activeWalk?.id)
        h.clock.advance(minutes: 1)
        let sighting = try await h.controller.addSighting(photo: samplePhotoData(), capturedAt: h.clock.now)
        // SIGHT-03, SIGHT-05
        #expect(sighting.walkID == walkID)
        #expect(sighting.capturedAt == h.at(minutes: 1))
        #expect(FileManager.default.fileExists(atPath: h.controller.photos.url(for: sighting.photoFileName).path))
        try h.relaunch()
        #expect(try h.store.sightings(forWalk: walkID).map(\.id) == [sighting.id])
    }

    @Test func aWalkTakesAtLeastFiftySightings() async throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        h.script([(.walking, 60)])
        let photo = samplePhotoData()
        for index in 0..<55 {
            h.clock.now = h.at(minutes: Double(index) * 0.1)
            try await h.controller.addSighting(photo: photo, capturedAt: h.clock.now)
        }
        #expect(h.controller.sightings.count == 55) // SIGHT-06
        #expect(try h.store.sightingCount(forWalk: h.controller.activeWalk!.id) == 55)
    }

    @Test func noSightingAfterTheWalkEndedItself() async throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        h.script([(.walking, 2), (.stationary, 60)])
        h.clock.advance(minutes: 8)
        await #expect(throws: WalkStoreError.walkAlreadyEnded) {
            _ = try await h.controller.addSighting(photo: samplePhotoData(), capturedAt: h.clock.now)
        }
        #expect(h.controller.finishedWalk != nil)
        #expect(h.controller.finishedWalk?.sightingCount == 0)
    }

    @Test func deletingASightingRemovesItsPhoto() async throws {
        let h = try LifecycleHarness()
        try h.controller.startWalk()
        let sighting = try await h.controller.addSighting(photo: samplePhotoData(), capturedAt: h.clock.now)
        let url = h.controller.photos.url(for: sighting.photoFileName)
        try h.controller.deleteSighting(sighting)
        #expect(!FileManager.default.fileExists(atPath: url.path))
        #expect(h.controller.sightings.isEmpty)
    }

    // MARK: Motion permission (M1-T5)

    @Test func firstStartNeedsTheExplanationThenThePrompt() async throws {
        let h = try LifecycleHarness()
        h.motion.authorization = .notDetermined
        #expect(h.controller.startReadiness == .needsMotionExplanation)
        h.motion.promptAnswer = .authorized
        #expect(await h.controller.requestMotionAccess() == .ready)
    }

    @Test(arguments: [
        (MotionAuthorization.denied, StartReadiness.motionDenied),
        (.restricted, .motionRestricted),
    ])
    func refusedAccessStartsNothing(answer: MotionAuthorization, readiness: StartReadiness) async throws {
        let h = try LifecycleHarness()
        h.motion.authorization = .notDetermined
        h.motion.promptAnswer = answer
        #expect(await h.controller.requestMotionAccess() == readiness)
        try h.controller.startWalk() // PERM-02, HON-02: no Walk and no Honour Walk
        #expect(h.controller.activeWalk == nil)
        #expect(try h.store.allWalks().isEmpty)
    }

    @Test func hardwareWithoutMotionStartsAnHonourWalk() throws {
        let h = try LifecycleHarness()
        h.motion.isAvailable = false
        h.motion.authorization = .notDetermined
        #expect(h.controller.startReadiness == .readyForHonourWalk(.deviceCannotRecordMotion)) // HON-01, OQ-08
        try h.controller.startWalk()
        #expect(try h.store.allWalks().map(\.isHonourWalk) == [true])
    }

    @Test func coreMotionStatesMapOneToOne() {
        #expect(CoreMotionSource.authorization(from: .notDetermined) == .notDetermined)
        #expect(CoreMotionSource.authorization(from: .authorized) == .authorized)
        #expect(CoreMotionSource.authorization(from: .denied) == .denied)
        #expect(CoreMotionSource.authorization(from: .restricted) == .restricted)
    }
}
