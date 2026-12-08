import Foundation
import Testing
@testable import TouchGrass

/// Honour Walks end to end through the Walk controller and the store (M5-T6, M5-T7), checked against the Walked-day
/// and Progress engines of M3 and M4.
@Suite("Honour Walk lifecycle", .serialized)
struct HonourWalkLifecycleTests {
    private func declared() throws -> LifecycleHarness {
        let h = try LifecycleHarness()
        try h.store.setDoesNotWalkOnFoot(true, at: h.clock.now)
        return h
    }

    private func sighting(_ h: LifecycleHarness, atMinute minute: Double) async throws {
        h.clock.now = h.at(minutes: minute)
        try await h.controller.addSighting(photo: samplePhotoData(), capturedAt: h.clock.now)
    }

    // MARK: HON-01, HON-07, SET-03

    @Test func theDeclarationIsOffByDefault() throws {
        let h = try LifecycleHarness()
        #expect(try h.store.doesNotWalkOnFoot() == false)
        #expect(h.controller.startReadiness == .ready)
    }

    @Test func withTheDeclarationOnEveryWalkIsAnHonourWalkWithoutAskingForMotion() throws {
        let h = try declared()
        h.motion.authorization = .notDetermined
        #expect(h.controller.startReadiness == .readyForHonourWalk(.declaration))
        try h.controller.startWalk()
        #expect(h.controller.activeWalk?.isHonourWalk == true)
        #expect(h.controller.countingState == .elapsedTime)
        #expect(h.motion.authorization == .notDetermined) // never asked
    }

    @Test func deniedMotionNeverOffersAnHonourWalk() throws {
        let h = try LifecycleHarness()
        h.motion.authorization = .denied
        #expect(h.controller.startReadiness == .motionDenied) // HON-02, PERM-02
        try h.controller.startWalk()
        #expect(try h.store.allWalks().isEmpty)
        h.motion.authorization = .restricted
        #expect(h.controller.startReadiness == .motionRestricted) // OQ-08
        try h.controller.startWalk()
        #expect(try h.store.allWalks().isEmpty)
    }

    @Test func togglingTheDeclarationAppliesFromTheNextWalkAndNeverChangesPastWalks() async throws {
        let h = try LifecycleHarness()
        h.script([(.walking, 30)])
        try h.controller.startWalk()
        try await sighting(h, atMinute: 1)
        h.clock.now = h.at(minutes: 11)
        await h.controller.finish()
        h.controller.acknowledgeFinish()

        h.clock.now = h.at(minutes: 20)
        try h.store.setDoesNotWalkOnFoot(true, at: h.clock.now)
        try h.controller.startWalk()
        let honour = try #require(h.controller.activeWalk)
        // Turning it off mid-Walk changes nothing about the Walk in progress.
        try h.store.setDoesNotWalkOnFoot(false, at: h.clock.now)
        #expect(h.controller.activeWalk?.isHonourWalk == true)
        h.clock.now = h.at(minutes: 21)
        await h.controller.finish()
        h.controller.acknowledgeFinish()

        let walks = try h.store.allWalks()
        #expect(walks.map(\.isHonourWalk) == [true, false]) // newest first
        #expect(walks.first?.id == honour.id)
        #expect(h.controller.startReadiness == .ready)
    }

    // MARK: HON-03, HON-08: elapsed time and a Sighting, no motion data

    @Test func anHonourWalkCompletesWithTenElapsedMinutesAndASightingWithoutReadingMotion() async throws {
        let h = try declared()
        try h.controller.startWalk()
        await h.controller.sceneDidBecomeActive()
        try await sighting(h, atMinute: 2)
        h.clock.now = h.at(minutes: 9)
        await h.controller.rebuild()
        #expect(h.controller.progress.walkingMinutes == 9)
        #expect(!h.controller.isBarMet)
        #expect(h.controller.missingForCompletion == .walkingMinutes(1))
        h.clock.now = h.at(minutes: 10)
        await h.controller.rebuild()
        #expect(h.controller.isBarMet)
        #expect(h.controller.activeWalk?.barMetAt == h.at(minutes: 10))
        h.clock.now = h.at(minutes: 12)
        await h.controller.finish()
        let finished = try #require(h.controller.finishedWalk)
        #expect(finished.result == .completed)
        #expect(finished.isHonourWalk)
        #expect(finished.walkingSeconds == 12 * 60)
        #expect(h.motion.queries.isEmpty) // HON-03: no motion data at all
        let walk = try #require(try h.store.allWalks().first)
        #expect(walk.isHonourWalk && walk.outcome == .completed && walk.endReason == .finished)
    }

    @Test func withoutASightingItIsAnUnfinishedWalk() async throws {
        let h = try declared()
        try h.controller.startWalk()
        h.clock.now = h.at(minutes: 30)
        await h.controller.rebuild()
        #expect(h.controller.missingForCompletion == .sighting)
        await h.controller.finish()
        #expect(h.controller.finishedWalk?.result == .unfinishedWithoutSighting)
    }

    @Test func finishingEarlyStatesWhatIsMissing() async throws {
        let h = try declared()
        try h.controller.startWalk()
        h.clock.now = h.at(minutes: 4)
        await h.controller.rebuild()
        #expect(h.controller.missingForCompletion == .walkingMinutesAndSighting(6)) // WALK-08, HON-04
        await h.controller.finish()
        #expect(h.controller.finishedWalk?.result == .unfinishedShortOfWalking)
    }

    // MARK: HON-04: ends itself 2 hours after it started

    @Test func itEndsItselfTwoHoursAfterItStartedEvenWhileTheAppWasClosed() async throws {
        let h = try declared()
        try h.controller.startWalk()
        try await sighting(h, atMinute: 5)
        h.controller.sceneDidLeaveForeground()
        h.clock.now = h.at(minutes: 400)
        try h.relaunch()
        await h.controller.sceneDidBecomeActive()
        let finished = try #require(h.controller.finishedWalk)
        #expect(finished.endReason == .timeLimit)
        #expect(finished.endTime == h.at(minutes: 120))
        #expect(finished.result == .completed) // the bar was met at 10 minutes
        #expect(finished.walkingSeconds == 2 * 60 * 60)
        #expect(h.controller.activeWalk == nil)
    }

    @Test func aWalkThatMetTheBarIsCompletedEvenIfTheAppIsTerminated() async throws {
        let h = try declared()
        try h.controller.startWalk()
        try await sighting(h, atMinute: 1)
        h.clock.now = h.at(minutes: 11)
        await h.controller.rebuild()
        try h.relaunch() // WALK-09: force-quit after the bar was met
        h.clock.now = h.at(minutes: 15)
        await h.controller.sceneDidBecomeActive()
        #expect(h.controller.isBarMet)
        await h.controller.finish()
        #expect(h.controller.finishedWalk?.result == .completed)
    }

    // MARK: HON-05: counts fully toward Walked days, the Streak, Streak Freeze earning, and Growth

    @Test func aCompletedHonourWalkCountsExactlyLikeAMotionWalk() async throws {
        let h = try declared()
        let first = LifecycleHarness.start
        for day in 0..<7 {
            let start = first.addingTimeInterval(Double(day) * 86_400)
            h.clock.now = start
            try h.controller.startWalk()
            h.clock.now = start.addingTimeInterval(60)
            try await h.controller.addSighting(photo: samplePhotoData(), capturedAt: h.clock.now)
            h.clock.now = start.addingTimeInterval(10 * 60)
            await h.controller.finish()
            #expect(h.controller.finishedWalk?.result == .completed)
            h.controller.acknowledgeFinish()
        }
        #expect(try h.store.allWalks().allSatisfy(\.isHonourWalk))
        let days = h.controller.walkedDays()
        #expect(days.walkedDays.count == 7) // M3's Walked days
        let progress = h.controller.walkerProgress()
        #expect(progress.streak == 7) // M4's Streak
        #expect(progress.heldStreakFreezes == 1) // a Streak Freeze earned at 7
        #expect(progress.growth == 7)
        #expect(progress.stage == .seedling)
    }

    // MARK: HON-06: the Journal knows which Walks are Honour Walks

    @Test func theJournalMarksTheDateAndItsSightings() async throws {
        let h = try declared()
        try h.controller.startWalk()
        try await sighting(h, atMinute: 1)
        h.clock.now = h.at(minutes: 10)
        await h.controller.finish()
        let day = try #require(try h.store.journalDay(LocalDate(h.at(minutes: 0), in: h.timeZone)))
        #expect(day.hasHonourWalk)
        #expect(day.walks.allSatisfy { $0.isHonourWalk })
    }

    // MARK: REM-09: the in-Walk nudge

    @Test func aWalkSchedulesOneNudgeElevenMinutesInAndASightingCancelsIt() async throws {
        let h = try LifecycleHarness()
        h.script([(.walking, 30)])
        try h.controller.startWalk()
        let walk = try #require(h.controller.activeWalk)
        try await Task.sleep(for: .milliseconds(50))
        let nudge = try #require(h.notifications.pending.first)
        #expect(nudge.identifier == ReminderRules.nudgeIdentifier(walkID: walk.id))
        #expect(nudge.kind == .nudge)
        #expect(nudge.trigger == .after(11 * 60))
        #expect(h.notifications.pending.count == 1)
        try await sighting(h, atMinute: 3)
        #expect(h.notifications.pending.isEmpty)
    }

    @Test func endingTheWalkCancelsTheNudge() async throws {
        let h = try declared()
        try h.controller.startWalk()
        try await Task.sleep(for: .milliseconds(50))
        #expect(h.notifications.pending.count == 1)
        h.clock.now = h.at(minutes: 2)
        await h.controller.finish()
        #expect(h.notifications.pending.isEmpty)
    }

    @Test func anAcceleratedDebugClockSchedulesTheNudgeInRealTime() {
        var clock = AppClock(now: { Date(timeIntervalSince1970: 0) }, tickInterval: .seconds(1))
        clock.scale = 60
        #expect(clock.realInterval(until: Date(timeIntervalSince1970: 660)) == 11)
        clock.scale = 1
        #expect(clock.realInterval(until: Date(timeIntervalSince1970: 660)) == 660)
        #expect(clock.realInterval(until: Date(timeIntervalSince1970: -5)) == 1)
    }
}
