import Foundation
import Testing
@testable import TouchGrass

/// Scheduling the daily reminders on the phone (M5-T3): what is pending follows the Walker's records, settings, and
/// notification permission.
@Suite("Reminder scheduling", .serialized)
struct ReminderSchedulerTests {
    private typealias R = ProgressRecords

    private func phone(reminderOn: Bool = true, minutes: Int = 8 * 60) throws -> (SyncWorld, SyncDevice) {
        let world = SyncWorld()
        world.clock.now = R.at("2026-12-01", "07:00")
        let phone = try world.device("A")
        try phone.store.completeOnboarding(plantName: "Fern", reminderMinutes: minutes, date: R.date("2026-12-01"), at: world.clock.now)
        if !reminderOn { try phone.store.setReminderEnabled(false, at: world.clock.now) }
        return (world, phone)
    }

    private func reminders(_ phone: SyncDevice) async -> [LocalNotificationRequest] {
        phone.scheduler.reschedule()
        await phone.scheduler.settle()
        return await phone.notifications.pendingRequests().filter { $0.kind == .reminder }.sorted { $0.identifier < $1.identifier }
    }

    @Test func remindersAreScheduledAtThePickedTimeWithThePlantsName() async throws {
        let (_, phone) = try phone()
        let pending = await reminders(phone)
        #expect(pending.count == ReminderRules.daysAhead)
        #expect(pending.first?.identifier == "reminder.2026-12-01")
        #expect(pending.first?.trigger == .calendar(DateComponents(year: 2026, month: 12, day: 1, hour: 8, minute: 0)))
        #expect(pending.allSatisfy { $0.body.contains("Fern") })
    }

    @Test func completingAWalkBeforeTheReminderTimeRemovesThatDatesReminder() async throws {
        let (world, phone) = try phone()
        #expect(await reminders(phone).first?.identifier == "reminder.2026-12-01")
        world.clock.now = R.at("2026-12-01", "07:10")
        try await phone.takeWalk(walkingMinutes: 10) // REM-03
        let pending = await reminders(phone)
        #expect(pending.first?.identifier == "reminder.2026-12-02")
        #expect(!pending.map(\.identifier).contains("reminder.2026-12-01"))
        #expect(phone.notifications.removedDelivered.contains("reminder.2026-12-01"))
    }

    @Test func turningTheReminderOffRemovesEveryReminderButNoNudge() async throws {
        let (world, phone) = try phone()
        try phone.controller.startWalk()
        try await Task.sleep(for: .milliseconds(50))
        #expect(await reminders(phone).count == ReminderRules.daysAhead)
        try phone.store.setReminderEnabled(false, at: world.clock.now) // REM-02
        #expect(await reminders(phone).isEmpty)
        #expect(phone.notifications.pending.contains { $0.kind == .nudge })
    }

    @Test func changingTheTimeMovesEveryReminder() async throws {
        let (world, phone) = try phone()
        try phone.store.setReminderMinutes(18 * 60 + 15, at: world.clock.now) // REM-02
        let pending = await reminders(phone)
        #expect(pending.count == ReminderRules.daysAhead)
        #expect(pending.allSatisfy {
            if case .calendar(let parts) = $0.trigger { parts.hour == 18 && parts.minute == 15 } else { false }
        })
    }

    @Test func withoutNotificationPermissionNothingIsScheduled() async throws {
        let (_, phone) = try phone()
        phone.notifications.access = .denied // PERM-04
        #expect(await reminders(phone).isEmpty)
        #expect(phone.scheduler.authorization == .denied)
        phone.notifications.access = .granted
        #expect(await reminders(phone).count == ReminderRules.daysAhead)
    }

    @Test func aRenamedPlantIsInTheNextReminders() async throws {
        let (world, phone) = try phone()
        _ = await reminders(phone)
        try phone.store.namePlant("Basil", at: world.clock.now)
        let pending = await reminders(phone)
        #expect(pending.allSatisfy { $0.body.contains("Basil") && !$0.body.contains("Fern") })
    }

    @Test func anUnchangedPlanIsNotScheduledAgain() async throws {
        let (_, phone) = try phone()
        _ = await reminders(phone)
        phone.notifications.removePending(["reminder.2026-12-05"])
        // Nothing the reminders depend on changed, so the scheduler does not redo its work.
        #expect(await reminders(phone).count == ReminderRules.daysAhead - 1)
        phone.scheduler.reschedule(force: true)
        await phone.scheduler.settle()
        #expect(await phone.notifications.pendingRequests().filter { $0.kind == .reminder }.count == ReminderRules.daysAhead)
    }

    @Test func aNewDayMovesTheWindowOn() async throws {
        let (world, phone) = try phone()
        _ = await reminders(phone)
        world.clock.now = R.at("2026-12-03", "09:00")
        let pending = await reminders(phone)
        #expect(pending.first?.identifier == "reminder.2026-12-04")
        #expect(pending.last?.identifier == "reminder.2026-12-16")
    }

    @Test func removingEverythingClearsRemindersAndNudges() async throws {
        let (_, phone) = try phone()
        try phone.controller.startWalk()
        _ = await reminders(phone)
        await phone.scheduler.removeAll()
        #expect(await phone.notifications.pendingRequests().isEmpty)
    }

    // MARK: REM-06: a tapped notification's destination

    @Test func aTappedReminderOpensHomeAndATappedNudgeOpensTheWalk() {
        #expect(NotificationRouter.destination(forKind: "reminder") == .home)
        #expect(NotificationRouter.destination(forKind: "nudge") == .walk)
        #expect(NotificationRouter.destination(forKind: nil) == .home)
        let router = NotificationRouter()
        router.open(.home)
        router.open(.home)
        #expect(router.requests == 2)
        #expect(router.destination == .home)
    }
}
