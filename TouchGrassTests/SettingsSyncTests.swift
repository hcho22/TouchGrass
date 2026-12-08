import Foundation
import Testing
@testable import TouchGrass

/// The settings that sync (`SET-06`, `OQ-37`): the reminder time and switch, the Plant's name, and the declaration
/// follow M2's sync, merge, and account-ownership rules; auto-save to Photos stays on its own iPhone.
@Suite("Settings sync", .serialized)
struct SettingsSyncTests {
    private func twoPhones() async throws -> (SyncWorld, SyncDevice, SyncDevice) {
        let world = SyncWorld()
        let phoneA = try world.device("A"), phoneB = try world.device("B")
        try phoneA.store.completeOnboarding(plantName: "Fern", reminderMinutes: 8 * 60, date: LocalDate("2026-12-01")!, at: world.clock.now)
        await phoneA.syncNow()
        await phoneB.syncNow()
        return (world, phoneA, phoneB)
    }

    @Test func theReminderThePlantsNameAndTheDeclarationReachTheOtherPhone() async throws {
        let (world, phoneA, phoneB) = try await twoPhones()
        #expect(try phoneB.store.reminderSettings() == ReminderSettings(minutes: 8 * 60, isEnabled: true))
        #expect(phoneB.controller.plantName() == "Fern")

        world.clock.advance(minutes: 1)
        try phoneA.store.setReminderMinutes(19 * 60 + 45, at: world.clock.now)
        try phoneA.store.setReminderEnabled(false, at: world.clock.now)
        try phoneA.store.namePlant("Basil", at: world.clock.now)
        try phoneA.store.setDoesNotWalkOnFoot(true, at: world.clock.now)
        await phoneA.syncNow()
        await phoneB.syncNow()

        #expect(try phoneB.store.reminderSettings() == ReminderSettings(minutes: 19 * 60 + 45, isEnabled: false))
        #expect(phoneB.controller.plantName() == "Basil")
        #expect(try phoneB.store.doesNotWalkOnFoot())
        // HON-07 on the other phone too: its next Walk is an Honour Walk.
        #expect(phoneB.controller.startReadiness == .readyForHonourWalk(.declaration))
    }

    @Test(arguments: [false, true])
    func concurrentChangesKeepTheMostRecentFieldByField(laterPhoneSyncsFirst: Bool) async throws {
        let (world, phoneA, phoneB) = try await twoPhones()
        phoneA.isOnline = false
        phoneB.isOnline = false
        world.clock.advance(minutes: 1)
        try phoneA.store.setReminderMinutes(7 * 60, at: world.clock.now)
        try phoneA.store.setDoesNotWalkOnFoot(true, at: world.clock.now)
        world.clock.advance(minutes: 1)
        try phoneB.store.setReminderMinutes(21 * 60, at: world.clock.now)
        try phoneB.store.namePlant("Clover", at: world.clock.now)
        world.clock.advance(minutes: 1)
        try phoneA.store.namePlant("Moss", at: world.clock.now)

        phoneA.isOnline = true
        phoneB.isOnline = true
        let (first, second) = laterPhoneSyncsFirst ? (phoneA, phoneB) : (phoneB, phoneA)
        await first.syncNow()
        await second.syncNow()
        await first.syncNow()

        for phone in [phoneA, phoneB] {
            #expect(try phone.store.reminderSettings().minutes == 21 * 60) // B's later change
            #expect(try phone.store.doesNotWalkOnFoot()) // A's, which nothing later touched
            #expect(phone.controller.plantName() == "Moss") // A's later rename
        }
    }

    @Test func autoSaveToPhotosStaysOnItsOwnPhone() async throws {
        let (_, phoneA, phoneB) = try await twoPhones()
        #expect(await phoneA.photoSaver.setAutoSave(true) == .granted)
        await phoneA.syncNow()
        await phoneB.syncNow()
        #expect(phoneA.photoSaver.isAutoSaveOn)
        #expect(!phoneB.photoSaver.isAutoSaveOn)
    }

    @Test func aSettingChangedForOneAccountNeverReachesAnother() async throws {
        let (world, phoneA, _) = try await twoPhones()
        let serverB = FakeCloudServer()
        // Account A's change is still waiting when the phone switches to account B.
        phoneA.isOnline = false
        world.clock.advance(minutes: 1)
        try phoneA.store.setReminderMinutes(6 * 60, at: world.clock.now)
        phoneA.isOnline = true
        phoneA.transport.signIn(to: serverB, as: "walkerB")
        await phoneA.syncNow()
        #expect(serverB.recordNames.isEmpty)
        // Account B has its own settings: none yet.
        #expect(try phoneA.store.reminderSettings() == ReminderSettings())
        #expect(phoneA.controller.plantName() == nil)

        world.clock.advance(minutes: 1)
        try phoneA.store.setReminderMinutes(10 * 60, at: world.clock.now)
        await phoneA.syncNow()
        #expect(serverB.record(CloudRecordID(.preferences, StableID.preferences))?.fields[CloudField.reminderMinutes] == .int(10 * 60))

        // Back on account A, its waiting change goes up, and account B's never does.
        phoneA.transport.signIn(to: world.server, as: "walker")
        await phoneA.syncNow()
        #expect(try phoneA.store.reminderSettings().minutes == 6 * 60)
        #expect(world.server.record(CloudRecordID(.preferences, StableID.preferences))?.fields[CloudField.reminderMinutes] == .int(6 * 60))
    }
}

/// Onboarding's record of what the Walker chose (M5-T1, M5-T2).
@Suite("Onboarding", .serialized)
struct OnboardingTests {
    private func freshDefaults() -> UserDefaults { UserDefaults(suiteName: "TouchGrassOnboarding-\(UUID().uuidString)")! }

    @Test func aFreshPhoneOnboardsAndSavesEverythingAtTheEnd() async throws {
        let world = SyncWorld()
        let phone = try world.device("A")
        let defaults = freshDefaults()
        let onboarding = Onboarding(store: phone.store, defaults: defaults)
        #expect(onboarding.step == .welcome)
        #expect(!onboarding.plantName.isEmpty) // ONB-02: an editable suggestion
        #expect(onboarding.reminderMinutes == 8 * 60) // ONB-03, OQ-24

        phone.isOnline = false
        await onboarding.runRestoreCheck(phone.sync)
        onboarding.continueFromWelcome()
        #expect(onboarding.step == .namePlant)
        onboarding.plantName = "   "
        onboarding.submitPlantName()
        #expect(onboarding.step == .namePlant) // does not continue until the name is valid
        onboarding.plantName = " Fern "
        onboarding.submitPlantName()
        #expect(onboarding.step == .reminder)
        #expect(try phone.store.isEmpty()) // nothing saved yet

        phone.notifications.access = .notDetermined
        phone.notifications.promptAnswer = .denied
        await onboarding.submitReminder(phone.scheduler)
        #expect(onboarding.step == .ready) // PERM-04: denial does not block
        #expect(onboarding.notificationAnswer == .denied)
        #expect(phone.notifications.promptCount == 1)

        try onboarding.finish(store: phone.store, now: world.clock.now, timeZone: ProgressRecords.london)
        #expect(onboarding.isDone)
        #expect(phone.controller.plantName() == "Fern")
        #expect(try phone.store.reminderSettings() == ReminderSettings(minutes: 8 * 60, isEnabled: true))
        #expect(try phone.store.preferences()?.onboardingDate == "2026-12-01") // ONB-08
        #expect(phone.controller.walkerProgress().stage == nil) // ONB-05: a seed

        // ONB-08: the onboarding date syncs.
        phone.isOnline = true
        await phone.syncNow()
        #expect(world.server.record(CloudRecordID(.preferences, StableID.preferences))?.fields[CloudField.onboardingDate] == .string("2026-12-01"))
        #expect(Onboarding(store: phone.store, defaults: defaults).isDone)
    }

    @Test func anInterruptedOnboardingStartsAgain() throws {
        let world = SyncWorld()
        let phone = try world.device("A")
        let defaults = freshDefaults()
        let first = Onboarding(store: phone.store, defaults: defaults)
        first.continueFromWelcome()
        // The app is terminated mid-way while a restore has already brought data in.
        try phone.store.createPlant(named: "Fern", at: world.clock.now)
        #expect(Onboarding(store: phone.store, defaults: defaults).step == .welcome)
    }

    @Test func aPhoneUpdatedFromBeforeOnboardingGoesStraightHome() async throws {
        let world = SyncWorld()
        let phone = try world.device("A")
        try await phone.takeWalk(walkingMinutes: 10)
        #expect(Onboarding(store: phone.store, defaults: freshDefaults()).isDone)
    }

    @Test func existingICloudDataSkipsNamingAndAsksOnlyForTheReminder() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A")
        try phoneA.store.completeOnboarding(plantName: "Fern", reminderMinutes: 7 * 60 + 15, date: LocalDate("2026-11-20")!, at: world.clock.now)
        try await phoneA.walkDays(from: LocalDate("2026-11-25")!, count: 4)
        await phoneA.syncNow()

        let phoneB = try world.device("B")
        let onboarding = Onboarding(store: phoneB.store, defaults: freshDefaults())
        await onboarding.runRestoreCheck(phoneB.sync)
        #expect(onboarding.restoreResult == .found) // ONB-06
        onboarding.continueFromWelcome()
        #expect(onboarding.step == .welcomeBack)
        #expect(phoneB.controller.plantName() == "Fern")
        #expect(phoneB.controller.walkerProgress().stage == .grassTuft) // the Growth Stage the welcome back shows
        onboarding.continueFromWelcomeBack(hasPlant: true, savedMinutes: try phoneB.store.preferences()?.reminderMinutes)
        #expect(onboarding.step == .reminder) // no naming step
        #expect(onboarding.reminderMinutes == 7 * 60 + 15)
        await onboarding.submitReminder(phoneB.scheduler)
        world.clock.now = ProgressRecords.at("2026-12-08")
        try onboarding.finish(store: phoneB.store, now: world.clock.now, timeZone: ProgressRecords.london)
        #expect(try phoneB.store.plants().map(\.name) == ["Fern"])
        #expect(try phoneB.store.preferences()?.onboardingDate == "2026-11-20") // the first device's date stays
    }

    @Test func remindersSwitchedOffOnAnotherDeviceStayOffAfterWelcomeBack() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A")
        try phoneA.store.completeOnboarding(plantName: "Fern", reminderMinutes: 8 * 60, date: LocalDate("2026-11-20")!, at: world.clock.now)
        world.clock.advance(minutes: 5)
        try phoneA.store.setReminderEnabled(false, at: world.clock.now)
        let switchedOffAt = world.clock.now
        await phoneA.syncNow()

        world.clock.advance(minutes: 10)
        let phoneB = try world.device("B")
        let onboarding = Onboarding(store: phoneB.store, defaults: freshDefaults())
        await onboarding.runRestoreCheck(phoneB.sync)
        onboarding.continueFromWelcome()
        onboarding.continueFromWelcomeBack(hasPlant: true, savedMinutes: try phoneB.store.preferences()?.reminderMinutes)
        await onboarding.submitReminder(phoneB.scheduler)
        try onboarding.finish(store: phoneB.store, now: world.clock.now, timeZone: ProgressRecords.london)
        #expect(try phoneB.store.reminderSettings().isEnabled == false) // ONB-06, SET-06
        #expect(try phoneB.store.preferences()?.reminderEnabledEditedAt == switchedOffAt)

        await phoneB.syncNow()
        await phoneA.syncNow()
        #expect(try phoneA.store.reminderSettings().isEnabled == false)
    }

    @Test func aSecondPlantMadeBeforeTheRestoreArrivedGivesWayToTheFirst() async throws {
        let world = SyncWorld()
        let phoneA = try world.device("A")
        try phoneA.store.completeOnboarding(plantName: "Fern", reminderMinutes: 8 * 60, date: LocalDate("2026-11-20")!, at: world.clock.now)
        await phoneA.syncNow()

        // A new phone that cannot reach iCloud onboards from scratch (SYNC-05).
        world.clock.advance(minutes: 10)
        let phoneB = try world.device("B")
        phoneB.isOnline = false
        let onboarding = Onboarding(store: phoneB.store, defaults: freshDefaults())
        await onboarding.runRestoreCheck(phoneB.sync)
        #expect(onboarding.restoreResult == .couldNotCheck)
        onboarding.continueFromWelcome()
        onboarding.plantName = "Basil"
        onboarding.submitPlantName()
        await onboarding.submitReminder(phoneB.scheduler)
        world.clock.now = ProgressRecords.at("2026-12-02")
        try onboarding.finish(store: phoneB.store, now: world.clock.now, timeZone: ProgressRecords.london)
        #expect(phoneB.controller.plantName() == "Basil")

        phoneB.isOnline = true
        await phoneB.syncNow()
        await phoneA.syncNow()
        for phone in [phoneA, phoneB] {
            #expect(try phone.store.plants().map(\.name) == ["Fern"])
            #expect(try phone.store.preferences()?.onboardingDate == "2026-11-20")
        }
    }

    @Test func restartingReturnsToTheWelcome() throws {
        let world = SyncWorld()
        let phone = try world.device("A")
        let defaults = freshDefaults()
        let onboarding = Onboarding(store: phone.store, defaults: defaults)
        onboarding.continueFromWelcome()
        let generation = onboarding.generation
        onboarding.restart()
        #expect(onboarding.step == .welcome)
        #expect(onboarding.restoreResult == nil)
        #expect(onboarding.generation == generation + 1)
        #expect(!Onboarding(store: phone.store, defaults: defaults).isDone)
    }
}
