import Foundation
import Observation

/// Keeps the phone's scheduled daily reminders in step with the Walker's records and settings (M5-T3).
///
/// Whenever anything a reminder depends on changes (the picked time, the switch, the Plant's name, a Walk or a Streak
/// Freeze spend, the current date, the time zone, or notification permission), it plans the reminders again with the
/// pure `ReminderPlanner` off the main thread and replaces the pending ones. A date that becomes a Walked day before its
/// reminder time loses its reminder (`REM-03`).
@Observable
final class ReminderScheduler {
    @ObservationIgnored let controller: WalkController
    @ObservationIgnored let notifications: LocalNotifications

    /// What iOS reports about notification permission, as last read.
    private(set) var authorization: NotificationAuthorization = .notDetermined

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var lastKey: Key?

    init(controller: WalkController, notifications: LocalNotifications) {
        self.controller = controller
        self.notifications = notifications
    }

    private var store: WalkStore { controller.store }

    /// Reads notification permission again, for example after the Walker comes back from the Settings app.
    @discardableResult
    func refreshAuthorization() async -> NotificationAuthorization {
        authorization = await notifications.authorization()
        return authorization
    }

    /// Shows the system prompt when permission is not determined (`ONB-03`, `PERM-04`), then plans the reminders.
    @discardableResult
    func requestAuthorization() async -> NotificationAuthorization {
        authorization = await notifications.requestAuthorization()
        reschedule()
        return authorization
    }

    /// Plans and schedules the reminders again if anything they depend on changed. Cheap to call often.
    func reschedule(force: Bool = false) {
        if force { lastKey = nil }
        let previous = task
        previous?.cancel()
        task = Task { [weak self] in
            await previous?.value
            guard !Task.isCancelled else { return }
            await self?.apply()
        }
    }

    /// Waits for the latest reschedule to finish, for tests.
    func settle() async {
        await task?.value
    }

    /// Removes every reminder and nudge, as when the Walker deletes all data (`SET-05`).
    func removeAll() async {
        task?.cancel()
        await task?.value
        lastKey = nil
        let pending = await notifications.pendingRequests()
        notifications.removePending(pending.map(\.identifier))
    }

    private struct Key: Equatable {
        var authorization: NotificationAuthorization
        var settings: ReminderSettings
        var plantName: String?
        var progressRevision: Int
        var today: LocalDate
        var timeZone: String
    }

    private func apply() async {
        let authorization = await notifications.authorization()
        guard !Task.isCancelled else { return }
        self.authorization = authorization
        let settings = (try? store.reminderSettings()) ?? ReminderSettings()
        let zone = controller.currentTimeZone()
        let now = controller.now()
        let key = Key(
            authorization: authorization, settings: settings, plantName: controller.plantName(),
            progressRevision: store.progressRevision, today: LocalDate(now, in: zone), timeZone: zone.identifier
        )
        guard key != lastKey else { return }

        let existing = await notifications.pendingRequests()
            .filter { $0.kind == .reminder }
            .map(\.identifier)
        guard !Task.isCancelled else { return }
        guard authorization == .granted, settings.isEnabled else {
            notifications.removePending(existing)
            lastKey = key
            return
        }

        let records = (try? store.progressRecords()) ?? (walks: [], spends: [])
        let input = ReminderPlanner.Input(
            now: now, timeZone: zone, timeZones: controller.timeZoneTimeline, reminderMinutes: settings.minutes,
            walks: records.walks, spends: records.spends
        )
        // Each date replays the Walker's progress, so the planning runs off the main thread.
        let plan = await Task.detached(priority: .utility) { ReminderPlanner.plan(input) }.value
        guard !Task.isCancelled else { return }

        let planned = Set(plan.map(\.identifier))
        notifications.removePending(existing.filter { !planned.contains($0) })
        let name = controller.plantName()
        for reminder in plan {
            guard !Task.isCancelled else { return }
            let text = L10n.Reminder.text(reminder.line, plantName: name, on: reminder.date)
            await notifications.add(LocalNotificationRequest(
                identifier: reminder.identifier, kind: .reminder, title: text.title, body: text.body,
                trigger: .calendar(reminder.fireComponents)
            ))
        }
        // Once today is a Walked day, its reminder no longer belongs in Notification Centre either.
        if !planned.contains(ReminderRules.reminderIdentifier(for: key.today)), controller.walkedDays().isTodayWalked {
            notifications.removeDelivered([ReminderRules.reminderIdentifier(for: key.today)])
        }
        guard !Task.isCancelled else { return }
        lastKey = key
    }
}

/// The daily reminder as the Walker set it: its time and whether it is on (`REM-02`).
nonisolated struct ReminderSettings: Equatable, Sendable {
    var minutes: Int = ReminderRules.defaultMinutes
    var isEnabled = false
}
