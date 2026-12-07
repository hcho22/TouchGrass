import Foundation

/// Every piece of Walker-facing copy, read from the one string catalog `Localizable.xcstrings` (`VOICE-04`).
///
/// Views never contain copy literals; they ask `L10n`.
/// `StringCatalogTests` checks that every key used here exists in the catalog and that the catalog has no
/// unused keys.
nonisolated enum L10n {
    static func tr(_ key: String) -> String {
        Bundle.main.localizedString(forKey: key, value: nil, table: nil)
    }

    static func format(_ key: String, _ arguments: any CVarArg...) -> String {
        String(format: tr(key), locale: .current, arguments: arguments)
    }

    enum Home {
        static var title: String { tr("home.title") }
        static var tagline: String { tr("home.tagline") }
        static var start: String { tr("home.start") }
        static var backToWalk: String { tr("home.backToWalk") }
        static func walkInProgress(minutes: Int) -> String {
            format("home.walkInProgress", minutes)
        }
        static var journal: String { tr("home.journal") }
        static var settings: String { tr("home.settings") }
        static var syncNoticeTitle: String { tr("home.syncNotice.title") }
        static var syncNoticeBody: String { tr("home.syncNotice.body") }
        static var syncNoticeDetails: String { tr("home.syncNotice.details") }
        static var syncNoticeDismiss: String { tr("home.syncNotice.dismiss") }
    }

    enum Journal {
        static var title: String { tr("journal.title") }
        static var emptyTitle: String { tr("journal.empty.title") }
        static var emptyBody: String { tr("journal.empty.body") }
        static var emptyStart: String { tr("journal.empty.start") }
        static var photoPending: String { tr("journal.photoPending") }

        /// A Sighting's VoiceOver description: its Lookalike when it has one, its capture time otherwise (`A11Y-01`).
        static func sightingAccessibility(lookalike: String, capturedAt: Date) -> String {
            lookalike.isEmpty
                ? format("journal.sighting.accessibility", capturedAt.formatted(date: .abbreviated, time: .shortened))
                : lookalike
        }
    }

    enum SightingDetail {
        static var title: String { tr("sighting.title") }
        static func capturedAt(_ date: Date) -> String {
            format("sighting.capturedAt", date.formatted(date: .complete, time: .shortened))
        }
        static var lookalikeLabel: String { tr("sighting.lookalike.label") }
    }

    enum Settings {
        static var title: String { tr("settings.title") }
        static var iCloudHeader: String { tr("settings.icloud.header") }
        static var iCloudFooter: String { tr("settings.icloud.footer") }
    }

    enum Sync {
        static func title(_ status: SyncStatus) -> String {
            switch status {
            case .notConfigured: tr("sync.notConfigured.title")
            case .checking: tr("sync.checking.title")
            case .syncing: tr("sync.syncing.title")
            case .upToDate: tr("sync.upToDate.title")
            case .waitingForNetwork: tr("sync.waiting.title")
            case .unavailable(.noAccount): tr("sync.noAccount.title")
            case .unavailable(.restricted): tr("sync.restricted.title")
            case .unavailable(.temporarilyUnavailable): tr("sync.temporarilyUnavailable.title")
            case .unavailable(.storageFull): tr("sync.storageFull.title")
            }
        }

        static func body(_ status: SyncStatus) -> String {
            switch status {
            case .notConfigured: tr("sync.notConfigured.body")
            case .checking: tr("sync.checking.body")
            case .syncing, .upToDate: tr("sync.active.body")
            case .waitingForNetwork: tr("sync.waiting.body")
            case .unavailable(.noAccount): tr("sync.noAccount.body")
            case .unavailable(.restricted): tr("sync.restricted.body")
            case .unavailable(.temporarilyUnavailable): tr("sync.temporarilyUnavailable.body")
            case .unavailable(.storageFull): tr("sync.storageFull.body")
            }
        }

        static func lastSynced(_ date: Date) -> String {
            format("sync.lastSynced", date.formatted(.relative(presentation: .named, unitsStyle: .wide)))
        }
    }

    enum FirstLaunch {
        static var checkingTitle: String { tr("firstLaunch.checking.title") }
        static var checkingBody: String { tr("firstLaunch.checking.body") }
        static var welcomeBackTitle: String { tr("firstLaunch.welcomeBack.title") }
        static var welcomeBackBody: String { tr("firstLaunch.welcomeBack.body") }
        static var walks: String { tr("firstLaunch.stat.walks") }
        static var sightings: String { tr("firstLaunch.stat.sightings") }
        static var `continue`: String { tr("firstLaunch.continue") }
    }

    enum Motion {
        static var explainTitle: String { tr("motion.explain.title") }
        static var explainBody: String { tr("motion.explain.body") }
        static var deniedTitle: String { tr("motion.denied.title") }
        static var deniedBody: String { tr("motion.denied.body") }
        static var restrictedBody: String { tr("motion.restricted.body") }
        static var unavailableTitle: String { tr("motion.unavailable.title") }
        static var unavailableBody: String { tr("motion.unavailable.body") }
    }

    enum Common {
        static var `continue`: String { tr("common.continue") }
        static var notNow: String { tr("common.notNow") }
        static var openSettings: String { tr("common.openSettings") }
        static var close: String { tr("common.close") }
    }

    enum Walk {
        static var minimize: String { tr("walk.minimize") }
        static func minutesCaption() -> String { format("walk.minutes.caption", WalkRules.barMinutes) }
        static func minutesAccessibility(minutes: Int) -> String {
            format("walk.minutes.accessibility", minutes, WalkRules.barMinutes)
        }
        static var statusCounting: String { tr("walk.status.counting") }
        static var statusPaused: String { tr("walk.status.paused") }
        static var statusUnavailable: String { tr("walk.status.unavailable") }
        static func sightings(_ count: Int) -> String {
            count == 0 ? tr("walk.sightings.none") : format("walk.sightings.count", count)
        }
        static var barMet: String { tr("walk.barMet") }
        static var camera: String { tr("walk.camera") }
        static var finish: String { tr("walk.finish") }
        static var confirmTitle: String { tr("walk.confirm.title") }
        static func confirmMessage(_ missing: WalkProgress.Missing) -> String {
            switch missing {
            case .walkingMinutes(let minutes): format("walk.confirm.minutes", minutes)
            case .sighting: tr("walk.confirm.sighting")
            case .walkingMinutesAndSighting(let minutes): format("walk.confirm.minutesAndSighting", minutes)
            }
        }
        static var keepWalking: String { tr("walk.confirm.keepWalking") }
        static var finishAnyway: String { tr("walk.confirm.finishAnyway") }
    }

    enum Camera {
        static var explainTitle: String { tr("camera.explain.title") }
        static var explainBody: String { tr("camera.explain.body") }
        static var deniedTitle: String { tr("camera.denied.title") }
        static var deniedBody: String { tr("camera.denied.body") }
        static var unavailable: String { tr("camera.unavailable") }
        static var close: String { tr("camera.close") }
        static var shutter: String { tr("camera.shutter") }
        static var saved: String { tr("camera.saved") }
        static var saveFailed: String { tr("camera.saveFailed") }
        static var done: String { tr("camera.done") }
        static var delete: String { tr("camera.delete") }
        static var deleteTitle: String { tr("camera.delete.title") }
        static var deleteMessage: String { tr("camera.delete.message") }
        static var deleteConfirm: String { tr("camera.delete.confirm") }
        static var deleteCancel: String { tr("camera.delete.cancel") }
        static func photoAccessibility(capturedAt: Date) -> String {
            format("camera.photo.accessibility", capturedAt.formatted(date: .omitted, time: .shortened))
        }
    }

    enum Finish {
        static var completedTitle: String { tr("finish.completed.title") }
        static var completedBody: String { tr("finish.completed.body") }
        static var shortTitle: String { tr("finish.short.title") }
        static func shortBody(minutes: Int) -> String { format("finish.short.body", minutes, WalkRules.barMinutes) }
        static func sightingsKept(_ count: Int) -> String {
            count == 1 ? tr("finish.short.sightingKept") : tr("finish.short.sightingsKept")
        }
        static var noSightingTitle: String { tr("finish.noSighting.title") }
        static var noSightingBody: String { tr("finish.noSighting.body") }
        static func autoEnded(at endTime: Date) -> String {
            format(
                "finish.autoEnded",
                endTime.formatted(date: .omitted, time: .shortened),
                Int(WalkRules.idleEndSeconds / 60)
            )
        }
        static var walkingMinutes: String { tr("finish.stat.walkingMinutes") }
        static var sightings: String { tr("finish.stat.sightings") }
        static var home: String { tr("finish.home") }
    }

    enum Errors {
        static var storageTitle: String { tr("error.storage.title") }
        static var storageBody: String { tr("error.storage.body") }
    }
}
