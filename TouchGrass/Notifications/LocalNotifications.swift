import Foundation
import UserNotifications

/// What iOS reports about the app's permission to show notifications.
nonisolated enum NotificationAuthorization: String, Equatable, Sendable {
    case notDetermined
    case granted
    case denied
}

/// One local notification to schedule: no network and no server (`REM-07`).
nonisolated struct LocalNotificationRequest: Equatable, Sendable {
    nonisolated enum Trigger: Equatable, Sendable {
        /// A wall-clock time with no time zone, which follows the phone's local clock (`REM-08`).
        case calendar(DateComponents)
        /// A delay from now, in seconds.
        case after(TimeInterval)
    }

    nonisolated enum Kind: String, Equatable, Sendable {
        /// The daily reminder; tapping it opens Home with Start ready (`REM-06`).
        case reminder
        /// The in-Walk nudge to take a Sighting (`REM-09`); tapping it opens the Walk.
        case nudge
    }

    var identifier: String
    var kind: Kind
    var title: String
    var body: String
    var trigger: Trigger

    /// The key of the kind in a notification's user info.
    static let kindKey = "TGKind"
}

/// The phone's local notifications, behind a protocol so tests and the simulator can stand in for the system.
protocol LocalNotifications: AnyObject {
    func authorization() async -> NotificationAuthorization
    /// Shows the system prompt when permission is not determined, and returns the resulting state.
    func requestAuthorization() async -> NotificationAuthorization
    func pendingRequests() async -> [LocalNotificationRequest]
    func add(_ request: LocalNotificationRequest) async
    func removePending(_ identifiers: [String])
    func removeDelivered(_ identifiers: [String])
}

/// The system's `UNUserNotificationCenter`.
final class SystemNotifications: LocalNotifications {
    private var center: UNUserNotificationCenter { .current() }

    func authorization() async -> NotificationAuthorization {
        Self.authorization(await center.notificationSettings().authorizationStatus)
    }

    func requestAuthorization() async -> NotificationAuthorization {
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        return await authorization()
    }

    func pendingRequests() async -> [LocalNotificationRequest] {
        await center.pendingNotificationRequests().compactMap { request in
            let kind = (request.content.userInfo[LocalNotificationRequest.kindKey] as? String).flatMap(LocalNotificationRequest.Kind.init(rawValue:))
            let trigger: LocalNotificationRequest.Trigger
            switch request.trigger {
            case let calendar as UNCalendarNotificationTrigger: trigger = .calendar(calendar.dateComponents)
            case let interval as UNTimeIntervalNotificationTrigger: trigger = .after(interval.timeInterval)
            default: return nil
            }
            return LocalNotificationRequest(
                identifier: request.identifier, kind: kind ?? .reminder, title: request.content.title, body: request.content.body, trigger: trigger
            )
        }
    }

    func add(_ request: LocalNotificationRequest) async {
        let content = UNMutableNotificationContent()
        content.title = request.title
        content.body = request.body
        content.sound = .default
        content.userInfo = [LocalNotificationRequest.kindKey: request.kind.rawValue]
        let trigger: UNNotificationTrigger = switch request.trigger {
        case .calendar(let components): UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        case .after(let seconds): UNTimeIntervalNotificationTrigger(timeInterval: max(1, seconds), repeats: false)
        }
        try? await center.add(UNNotificationRequest(identifier: request.identifier, content: content, trigger: trigger))
    }

    func removePending(_ identifiers: [String]) {
        guard !identifiers.isEmpty else { return }
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func removeDelivered(_ identifiers: [String]) {
        guard !identifiers.isEmpty else { return }
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    private static func authorization(_ status: UNAuthorizationStatus) -> NotificationAuthorization {
        switch status {
        case .notDetermined: .notDetermined
        case .authorized, .provisional, .ephemeral: .granted
        default: .denied
        }
    }
}

#if DEBUG
/// An in-memory stand-in for the system's notifications, for unit tests and the simulator's UI tests, whose permission
/// state and prompt answer the caller sets.
final class FakeNotifications: LocalNotifications {
    var access: NotificationAuthorization
    var promptAnswer: NotificationAuthorization
    private(set) var pending: [LocalNotificationRequest] = []
    private(set) var removedDelivered: [String] = []
    private(set) var promptCount = 0

    init(access: NotificationAuthorization = .granted, promptAnswer: NotificationAuthorization = .granted) {
        self.access = access
        self.promptAnswer = promptAnswer
    }

    func authorization() async -> NotificationAuthorization { access }

    func requestAuthorization() async -> NotificationAuthorization {
        if access == .notDetermined {
            promptCount += 1
            access = promptAnswer
        }
        return access
    }

    func pendingRequests() async -> [LocalNotificationRequest] { pending }

    func add(_ request: LocalNotificationRequest) async {
        // Like the system, a request is dropped without permission, and one with the same identifier replaces it.
        guard access == .granted else { return }
        pending.removeAll { $0.identifier == request.identifier }
        pending.append(request)
    }

    func removePending(_ identifiers: [String]) {
        pending.removeAll { identifiers.contains($0.identifier) }
    }

    func removeDelivered(_ identifiers: [String]) {
        removedDelivered += identifiers
    }
}
#endif
