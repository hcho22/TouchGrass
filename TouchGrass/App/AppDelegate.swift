import Observation
import UIKit
import UserNotifications

/// Where a tapped notification takes the Walker: the daily reminder opens Home with Start ready (`REM-06`), and the
/// in-Walk nudge opens the Walk it is about (`REM-09`).
@Observable
final class NotificationRouter {
    static let shared = NotificationRouter()

    enum Destination: Equatable {
        case home
        case walk
    }

    /// The latest destination asked for, and a count that goes up with every tap so the same one can be asked twice.
    private(set) var destination: Destination?
    private(set) var requests = 0

    func open(_ destination: Destination) {
        self.destination = destination
        requests += 1
    }

    /// Where a notification of `kind` leads.
    static func destination(forKind kind: String?) -> Destination {
        kind == LocalNotificationRequest.Kind.nudge.rawValue ? .walk : .home
    }
}

/// Receives notification taps, including the one that launches the app, which is why it is set as the notification
/// centre's delegate as soon as the app finishes launching.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let kind = response.notification.request.content.userInfo[LocalNotificationRequest.kindKey] as? String
        await MainActor.run {
            NotificationRouter.shared.open(NotificationRouter.destination(forKind: kind))
        }
    }

    /// A reminder that arrives while Touch Grass is open still shows, so the Walker sees it the same way.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}

/// Deletes all of the Walker's data from this device and their iCloud, then returns the app to its first launch
/// (`SET-05`, `OQ-28`, ADR 0007).
@MainActor
final class DataEraser {
    let controller: WalkController
    let sync: SyncCoordinator
    let scheduler: ReminderScheduler
    let photoSaver: PhotoSaver
    let onboarding: Onboarding
    private let defaults: UserDefaults

    init(controller: WalkController, sync: SyncCoordinator, scheduler: ReminderScheduler, photoSaver: PhotoSaver,
         onboarding: Onboarding, defaults: UserDefaults = .standard) {
        self.controller = controller
        self.sync = sync
        self.scheduler = scheduler
        self.photoSaver = photoSaver
        self.onboarding = onboarding
        self.defaults = defaults
    }

    func eraseEverything() async throws {
        // Learn about records other devices sent since the last sync, so their deletion goes to iCloud too.
        await sync.fetchBeforeDeletingEverything()
        controller.forgetEverything()
        let photoFiles = try controller.store.deleteAllData()
        let photos = controller.photos
        await Task.detached(priority: .userInitiated) {
            for file in photoFiles { try? photos.delete(fileName: file) }
        }.value
        await scheduler.removeAll()
        await photoSaver.setAutoSave(false)
        sync.forgetNotice()
        onboarding.restart()
        // Send the deletions now when iCloud is reachable; otherwise they wait in the outbox (`OFF-02`).
        Task { await sync.sendNow() }
    }
}
