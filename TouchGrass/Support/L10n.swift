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
        static var todayNotYetTitle: String { tr("home.today.notYet.title") }
        /// What makes today a Walked day: walking minutes, or elapsed minutes when the Walker's Walks are Honour Walks
        /// (`HON-08`).
        static func todayNotYetBody(countsElapsedTime: Bool) -> String {
            countsElapsedTime
                ? format("home.today.notYet.honour.body", WalkRules.barMinutes)
                : format("home.today.notYet.body", WalkRules.barMinutes)
        }
        static var todayWalkedTitle: String { tr("home.today.walked.title") }
        static var todayWalkedBody: String { tr("home.today.walked.body") }
        static func walkCountsForTitle(_ date: LocalDate) -> String {
            format("home.walkCountsFor.title", date.representativeInstant().formatted(.dateTime.weekday(.wide)))
        }
        static func walkCountsForBody(_ date: LocalDate) -> String {
            format("home.walkCountsFor.body", Journal.dateTitle(date))
        }

        /// The banner for a missed date a Streak Freeze can still cover, with its deadline (`FRZ-10`).
        static func freezeBannerTitle(_ date: LocalDate) -> String {
            format("home.freezeBanner.title", date.representativeInstant().formatted(.dateTime.weekday(.wide)))
        }

        /// - Parameter lastDate: The last date on which the Streak Freeze can still be spent.
        static func freezeBannerBody(_ date: LocalDate, until lastDate: LocalDate, today: LocalDate) -> String {
            lastDate == today
                ? format("home.freezeBanner.body.today", Journal.dateInYear(date))
                : format("home.freezeBanner.body.date", Journal.dateInYear(date), Journal.dateInYear(lastDate))
        }

        static var undoneTitle: String { tr("home.undone.title") }
        static func undoneBody(_ date: LocalDate) -> String { format("home.undone.body", Journal.dateInYear(date)) }
        static var undoneDismiss: String { tr("home.undone.dismiss") }
    }

    enum Plant {
        static var title: String { tr("plant.title") }
        static var defaultName: String { tr("plant.defaultName") }

        /// The Plant's name, or "Your Plant" before the Walker names it (`PLANT-01`).
        static func name(_ name: String?) -> String {
            guard let name, !name.isEmpty else { return defaultName }
            return name
        }

        /// The Growth Stage in lowercase for sentences, or "seed" (`PLANT-03`, `PLANT-04`).
        static func stage(_ stage: GrowthStage?) -> String {
            switch stage {
            case nil: tr("plant.stage.seed")
            case .sprout: tr("plant.stage.sprout")
            case .grassTuft: tr("plant.stage.grassTuft")
            case .seedling: tr("plant.stage.seedling")
            case .sapling: tr("plant.stage.sapling")
            case .youngTree: tr("plant.stage.youngTree")
            case .tree: tr("plant.stage.tree")
            case .floweringTree: tr("plant.stage.floweringTree")
            case .ancientTree: tr("plant.stage.ancientTree")
            }
        }

        /// The Growth Stage as a label, such as "Young tree".
        static func stageLabel(_ stage: GrowthStage?) -> String {
            let name = Self.stage(stage)
            return name.prefix(1).uppercased() + name.dropFirst()
        }

        static func season(_ season: PlantSeason) -> String {
            switch season {
            case .spring: tr("plant.season.spring")
            case .summer: tr("plant.season.summer")
            case .autumn: tr("plant.season.autumn")
            case .winter: tr("plant.season.winter")
            }
        }

        /// The Plant's VoiceOver description: its name, Growth Stage, and Wilting state (`A11Y-01`).
        static func accessibility(name: String?, look: PlantLook) -> String {
            look.isWilting
                ? format("plant.art.accessibility.wilting", Self.name(name), stage(look.stage))
                : format("plant.art.accessibility", Self.name(name), stage(look.stage))
        }

        static var openHint: String { tr("plant.open.hint") }
        static var wilting: String { tr("plant.wilting") }
        static func wiltingBody(name: String?) -> String { format("plant.wilting.body", Self.name(name)) }
        static var seedBody: String { tr("plant.seed.body") }
        static var growth: String { tr("plant.growth") }
        static func next(_ stage: GrowthStage) -> String { format("plant.next", stageLabel(stage)) }
        static func moreGrowth(_ amount: Int) -> String { format("plant.moreGrowth", amount) }
        static func seasonalLook(_ season: PlantSeason) -> String { format("plant.seasonalLook", Self.season(season)) }
        static var ancientBody: String { tr("plant.ancient.body") }
        static var streak: String { tr("plant.streak") }
        static var longestStreak: String { tr("plant.longestStreak") }
        static var freezes: String { tr("plant.freezes") }
        static func freezesAccessibility(_ held: Int) -> String { format("plant.freezes.accessibility", held) }
        static var aheadHeader: String { tr("plant.ahead.header") }
        static var aheadFooter: String { tr("plant.ahead.footer") }
        static var aheadNone: String { tr("plant.ahead.none") }
        static var cover: String { tr("plant.ahead.cover") }
        static func coverAccessibility(_ date: LocalDate) -> String { format("plant.ahead.cover.accessibility", Journal.dateTitle(date)) }
        static var covered: String { tr("plant.ahead.covered") }
        static var takeBack: String { tr("plant.ahead.takeBack") }
        static func takeBackAccessibility(_ date: LocalDate) -> String {
            format("plant.ahead.takeBack.accessibility", Journal.dateTitle(date))
        }
    }

    /// Spending and taking back Streak Freezes (section 7.10).
    enum Freeze {
        static var spend: String { tr("freeze.spend") }
        static func confirmTitle(_ date: LocalDate) -> String { format("freeze.confirm.title", Journal.dateInYear(date)) }
        static func confirmMessage(missedDate: Bool, heldAfter: Int) -> String {
            let first = missedDate ? tr("freeze.confirm.missed") : tr("freeze.confirm.advance")
            return first + " " + (heldAfter == 0 ? tr("freeze.confirm.lastOne") : format("freeze.confirm.left", heldAfter))
        }
        static func takeBackTitle(_ date: LocalDate) -> String { format("freeze.takeBack.title", Journal.dateInYear(date)) }
        static func takeBackMessage(alreadyHoldingMost: Bool) -> String {
            alreadyHoldingMost ? tr("freeze.takeBack.bodyFull") : tr("freeze.takeBack.body")
        }
        static var takeBackConfirm: String { tr("freeze.takeBack.confirm") }
    }

    enum Journal {
        static var title: String { tr("journal.title") }
        static var emptyTitle: String { tr("journal.empty.title") }
        static var emptyBody: String { tr("journal.empty.body") }
        static var emptyStart: String { tr("journal.empty.start") }
        static var photoPending: String { tr("journal.photoPending") }
        static var modeLabel: String { tr("journal.mode.label") }
        static var modeCalendar: String { tr("journal.mode.calendar") }
        static var modeGrid: String { tr("journal.mode.grid") }
        static var gridEmpty: String { tr("journal.grid.empty") }
        static var previousMonth: String { tr("journal.previousMonth") }
        static var nextMonth: String { tr("journal.nextMonth") }
        static var today: String { tr("journal.today") }
        static var walkedDay: String { tr("journal.walkedDay") }
        static var notWalkedDay: String { tr("journal.notWalkedDay") }
        static var noSightingsLeft: String { tr("journal.noSightingsLeft") }
        static var onlyUnfinished: String { tr("journal.onlyUnfinished") }
        static var favouriteBadge: String { tr("journal.favouriteBadge") }
        static var openDayHint: String { tr("journal.openDay.hint") }
        static var openDay: String { tr("journal.openDay") }
        static var noSightingsLeftBody: String { tr("journal.noSightingsLeft.body") }
        static var unfinishedBody: String { tr("journal.unfinished.body") }
        static var walkWithoutSightingsBody: String { tr("journal.walkWithoutSightings.body") }
        static var nothingYetToday: String { tr("journal.nothingYetToday") }
        static var nothingOnDate: String { tr("journal.nothingOnDate") }
        static var noLookalike: String { tr("journal.noLookalike") }
        static var completedWalk: String { tr("journal.completedWalk") }
        static var unfinishedWalk: String { tr("journal.unfinishedWalk") }
        static var walkInProgress: String { tr("journal.walkInProgress") }
        static var honourWalk: String { tr("journal.honourWalk") }
        static var covered: String { tr("journal.covered") }
        static var coveredBody: String { tr("journal.covered.body") }

        /// A calendar month, such as "December 2026".
        static func monthTitle(_ month: LocalDate) -> String {
            month.representativeInstant().formatted(.dateTime.month(.wide).year())
        }

        /// A date in full, such as "Sunday, 6 December 2026" in the Walker's own format.
        static func dateTitle(_ date: LocalDate) -> String {
            date.representativeInstant().formatted(.dateTime.weekday(.wide).day().month(.wide).year())
        }

        /// A recent date in full but without its year, such as "Sunday, 6 December".
        static func dateInYear(_ date: LocalDate) -> String {
            date.representativeInstant().formatted(.dateTime.weekday(.wide).day().month(.wide))
        }

        /// A date short enough for a navigation bar, such as "Sun, 6 Dec".
        static func dayTitle(_ date: LocalDate) -> String {
            date.representativeInstant().formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        }

        /// A Favourite Sighting's VoiceOver description: its Lookalike when it has one (`A11Y-01`).
        static func favouriteAccessibility(_ lookalike: String?) -> String {
            lookalike.map { format("journal.favourite.accessibility", $0) } ?? tr("journal.favourite.accessibility.noLookalike")
        }

        static func walkHeading(startTime: Date) -> String {
            format("journal.walk.heading", startTime.formatted(date: .omitted, time: .shortened))
        }

        /// A Walk's walking minutes, or an Honour Walk's elapsed minutes (`HON-03`).
        static func walkMinutes(_ walkingSeconds: TimeInterval, honour: Bool = false) -> String {
            let minutes = WalkProgress(walkingSeconds: walkingSeconds, sightingCount: 0).walkingMinutes
            return honour ? format("journal.walk.honourMinutes", minutes) : format("journal.walk.minutes", minutes)
        }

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
        static func belongsTo(_ date: LocalDate) -> String { format("sighting.belongsTo", Journal.dateTitle(date)) }
        static var isFavourite: String { tr("sighting.isFavourite") }
        static var makeFavourite: String { tr("sighting.makeFavourite") }
        static var saveToPhotos: String { tr("sighting.saveToPhotos") }
        static var savedToPhotos: String { tr("sighting.savedToPhotos") }
        static var saveToPhotosFailed: String { tr("sighting.saveToPhotosFailed") }
    }

    enum Photos {
        static var explainTitle: String { tr("photos.explain.title") }
        static var explainBody: String { tr("photos.explain.body") }
        static var deniedTitle: String { tr("photos.denied.title") }
        static var deniedBody: String { tr("photos.denied.body") }
        static var autoSaveDeniedBody: String { tr("photos.autoSaveDenied.body") }
    }

    enum Settings {
        static var title: String { tr("settings.title") }
        static var iCloudHeader: String { tr("settings.icloud.header") }
        static var iCloudFooter: String { tr("settings.icloud.footer") }
        static var sightingsHeader: String { tr("settings.sightings.header") }
        static var autoSaveTitle: String { tr("settings.autoSave.title") }
        static var autoSaveBody: String { tr("settings.autoSave.body") }
        static var autoSaveFooter: String { tr("settings.autoSave.footer") }

        static var reminderHeader: String { tr("settings.reminder.header") }
        static var reminderTitle: String { tr("settings.reminder.title") }
        static var reminderBody: String { tr("settings.reminder.body") }
        static var reminderTime: String { tr("settings.reminder.time") }
        static var reminderFooter: String { tr("settings.reminder.footer") }
        static var reminderDeniedFooter: String { tr("settings.reminder.deniedFooter") }
        static var notificationsOffTitle: String { tr("settings.notificationsOff.title") }
        static var notificationsOffBody: String { tr("settings.notificationsOff.body") }

        static var plantHeader: String { tr("settings.plant.header") }
        static var plantName: String { tr("settings.plant.name") }
        static var renameTitle: String { tr("settings.rename.title") }
        static var renameSave: String { tr("settings.rename.save") }

        static var walkingHeader: String { tr("settings.walking.header") }
        static var declarationTitle: String { tr("settings.declaration.title") }
        static var declarationFooter: String { format("settings.declaration.footer", WalkRules.barMinutes) }

        static var permissionsHeader: String { tr("settings.permissions.header") }
        static var permissionsFooter: String { tr("settings.permissions.footer") }
        static func permissionTitle(_ permission: Permission) -> String {
            switch permission {
            case .motion: tr("settings.permission.motion")
            case .camera: tr("settings.permission.camera")
            case .notifications: tr("settings.permission.notifications")
            case .photos: tr("settings.permission.photos")
            }
        }
        static func permissionStatus(_ status: PermissionStatus, _ permission: Permission) -> String {
            switch status {
            case .granted: tr("settings.permission.granted")
            case .denied: tr("settings.permission.denied")
            case .unavailable: tr("settings.permission.unavailable")
            case .notAsked:
                switch permission {
                case .motion: tr("settings.permission.notAsked.motion")
                case .camera: tr("settings.permission.notAsked.camera")
                case .notifications: tr("settings.permission.notAsked.notifications")
                case .photos: tr("settings.permission.notAsked.photos")
                }
            }
        }

        static var aboutHeader: String { tr("settings.about.header") }
        static var privacyBody: String { tr("settings.privacy.body") }
        static var version: String { tr("settings.version") }
        static func versionValue(_ version: String, build: String) -> String { format("settings.version.value", version, build) }

        static var deleteAll: String { tr("settings.deleteAll") }
        static var deleteAllFooter: String { tr("settings.deleteAll.footer") }
        static var deleteTitle: String { tr("delete.title") }
        static var deleteBody: String { tr("delete.body") }
        static func deletePrompt(_ name: String) -> String { format("delete.prompt", name) }
        static var deleteConfirm: String { tr("delete.confirm") }
        static var deleteFailed: String { tr("delete.failed") }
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
    }

    enum Common {
        static var `continue`: String { tr("common.continue") }
        static var notNow: String { tr("common.notNow") }
        static var openSettings: String { tr("common.openSettings") }
        static var close: String { tr("common.close") }
        static var cancel: String { tr("common.cancel") }
    }

    enum Walk {
        static var minimize: String { tr("walk.minimize") }
        static func minutesCaption(honour: Bool = false) -> String {
            honour ? format("walk.honour.minutes.caption", WalkRules.barMinutes) : format("walk.minutes.caption", WalkRules.barMinutes)
        }
        static func minutesAccessibility(minutes: Int, honour: Bool = false) -> String {
            honour
                ? format("walk.honour.minutes.accessibility", minutes, WalkRules.barMinutes)
                : format("walk.minutes.accessibility", minutes, WalkRules.barMinutes)
        }
        /// The Honour Walk's status line: elapsed time is what counts (`HON-08`).
        static var statusHonour: String { tr("walk.status.honour") }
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
        static func confirmMessage(_ missing: WalkProgress.Missing, honour: Bool = false) -> String {
            switch missing {
            case .walkingMinutes(let minutes):
                honour ? format("walk.honour.confirm.minutes", minutes) : format("walk.confirm.minutes", minutes)
            case .sighting: tr("walk.confirm.sighting")
            case .walkingMinutesAndSighting(let minutes):
                honour ? format("walk.honour.confirm.minutesAndSighting", minutes) : format("walk.confirm.minutesAndSighting", minutes)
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
        static var autoSaved: String { tr("camera.autoSaved") }
        static var autoSaveDenied: String { tr("camera.autoSaveDenied") }
        static var autoSaveFailed: String { tr("camera.autoSaveFailed") }
        static func photoAccessibility(capturedAt: Date) -> String {
            format("camera.photo.accessibility", capturedAt.formatted(date: .omitted, time: .shortened))
        }
    }

    enum Finish {
        static var completedTitle: String { tr("finish.completed.title") }
        /// An Honour Walk counts elapsed minutes, so its copy never mentions walking (`HON-06`, `VOICE-02`).
        static func completedBody(honour: Bool) -> String {
            honour ? tr("finish.honour.completed.body") : tr("finish.completed.body")
        }
        static var shortTitle: String { tr("finish.short.title") }
        static func shortBody(minutes: Int, honour: Bool = false) -> String {
            honour
                ? format("finish.honour.short.body", minutes, WalkRules.barMinutes)
                : format("finish.short.body", minutes, WalkRules.barMinutes)
        }
        /// An Honour Walk that ended itself 2 hours after it started (`HON-04`).
        static func timeLimitEnded(at endTime: Date) -> String {
            format("finish.honour.timeLimit", endTime.formatted(date: .omitted, time: .shortened), Int(HonourWalkRules.timeLimit / 3600))
        }
        static var honourMinutes: String { tr("finish.stat.honourMinutes") }
        static func sightingsKept(_ count: Int) -> String {
            count == 1 ? tr("finish.short.sightingKept") : tr("finish.short.sightingsKept")
        }
        static var noSightingTitle: String { tr("finish.noSighting.title") }
        static func noSightingBody(honour: Bool) -> String {
            honour ? tr("finish.honour.noSighting.body") : tr("finish.noSighting.body")
        }
        static func autoEnded(at endTime: Date) -> String {
            format(
                "finish.autoEnded",
                endTime.formatted(date: .omitted, time: .shortened),
                Int(WalkRules.idleEndSeconds / 60)
            )
        }
        static var growth: String { tr("finish.stat.growth") }
        static var streak: String { tr("finish.stat.streak") }

        /// What the Walked day brought the Plant, named by `name`, when it reached a new Growth Stage (section 7.7).
        static func newStage(_ stage: GrowthStage, name: String?) -> String {
            let plant = Plant.name(name)
            return switch stage {
            case .sprout: format("finish.newStage.sprout", plant)
            case .grassTuft: format("finish.newStage.grassTuft", plant)
            case .seedling: format("finish.newStage.seedling", plant)
            case .sapling: format("finish.newStage.sapling", plant)
            case .youngTree: format("finish.newStage.youngTree", plant)
            case .tree: format("finish.newStage.tree", plant)
            case .floweringTree: format("finish.newStage.floweringTree", plant)
            case .ancientTree: format("finish.newStage.ancientTree", plant)
            }
        }

        static func freezeEarned(_ arrival: FreezeArrival, streak: Int) -> String {
            arrival == .kept ? format("finish.freezeEarned", streak) : format("finish.freezeNotKept", streak)
        }

        static func freezeReturned(_ arrival: FreezeArrival) -> String {
            arrival == .kept ? tr("finish.freezeReturned") : tr("finish.freezeReturnedNotKept")
        }

        /// A Completed Walk on a date that was already a Walked day (`WALK-13`).
        static func bonus(date: LocalDate, today: LocalDate) -> String {
            date == today ? tr("finish.bonus.today") : format("finish.bonus.date", Journal.dateTitle(date))
        }

        static var walkingMinutes: String { tr("finish.stat.walkingMinutes") }
        static var sightings: String { tr("finish.stat.sightings") }
        static var home: String { tr("finish.home") }
    }

    /// Onboarding (section 7.1).
    enum Onboarding {
        /// One of the editable suggested names for the Plant (`ONB-02`).
        static func suggestedName(seed: Int) -> String {
            let names = [
                tr("onboarding.suggestion.1"), tr("onboarding.suggestion.2"), tr("onboarding.suggestion.3"),
                tr("onboarding.suggestion.4"), tr("onboarding.suggestion.5"), tr("onboarding.suggestion.6"),
                tr("onboarding.suggestion.7"), tr("onboarding.suggestion.8"),
            ]
            return names[((seed % names.count) + names.count) % names.count]
        }

        static var welcomeTitle: String { tr("onboarding.welcome.title") }
        static var welcomeBody: String { tr("onboarding.welcome.body") }
        static var barWalkTitle: String { tr("onboarding.bar.walk.title") }
        static var barWalkBody: String { tr("onboarding.bar.walk.body") }
        static var barMinutesTitle: String { format("onboarding.bar.minutes.title", WalkRules.barMinutes) }
        static var barMinutesBody: String { tr("onboarding.bar.minutes.body") }
        static var barSightingTitle: String { tr("onboarding.bar.sighting.title") }
        static var barSightingBody: String { tr("onboarding.bar.sighting.body") }
        static var welcomeGrow: String { tr("onboarding.welcome.grow") }
        /// "Welcome back" with the Plant's name and Growth Stage (`ONB-06`).
        static func welcomeBackPlant(name: String?, look: PlantLook) -> String {
            look.stage == nil
                ? format("onboarding.welcomeBack.seed", Plant.name(name))
                : format("onboarding.welcomeBack.plant", Plant.name(name), Plant.stage(look.stage))
        }
        static var welcomeBackNoPlant: String { tr("onboarding.welcomeBack.noPlant") }
        static var nameTitle: String { tr("onboarding.name.title") }
        static var nameBody: String { tr("onboarding.name.body") }
        static var namePlaceholder: String { tr("onboarding.name.placeholder") }
        static var nameFieldLabel: String { tr("onboarding.name.label") }
        static func nameHint(_ isValid: Bool) -> String {
            isValid ? format("onboarding.name.hint", PlantName.maxLength) : format("onboarding.name.hint.invalid", PlantName.maxLength)
        }
        static var reminderTitle: String { tr("onboarding.reminder.title") }
        static var reminderBody: String { tr("onboarding.reminder.body") }
        static var readyTitle: String { tr("onboarding.ready.title") }
        static func readySeed(name: String?) -> String { format("onboarding.ready.seed", Plant.name(name)) }
        static func readyBack(name: String?) -> String { format("onboarding.ready.back", Plant.name(name)) }
        static var readyPermissionsTitle: String { tr("onboarding.ready.permissions.title") }
        static var readyPermissionsBody: String { tr("onboarding.ready.permissions.body") }
        static var readyRemindersOffTitle: String { tr("onboarding.ready.remindersOff.title") }
        static var readyRemindersOffBody: String { tr("onboarding.ready.remindersOff.body") }
        static var readyStart: String { tr("onboarding.ready.start") }
        static var saveFailed: String { tr("onboarding.saveFailed") }
        static var back: String { tr("onboarding.back") }
    }

    /// The daily reminder and the in-Walk nudge (sections 6.10, 7.12).
    enum Reminder {
        /// A date's reminder: playful, with the Plant's name and state, never shaming (`REM-04`, `VOICE-02`), and the
        /// deadline when a missed date can still be covered (`REM-05`).
        static func text(_ line: ReminderLine, plantName: String?, on date: LocalDate) -> (title: String, body: String) {
            let name = Plant.name(plantName)
            switch line {
            case .seed(let variant):
                let bodies = [
                    format("reminder.seed.1", name), format("reminder.seed.2", name),
                    format("reminder.seed.3", name), format("reminder.seed.4", name),
                ]
                return (tr("reminder.title"), bodies[variant % bodies.count])
            case .growing(let variant):
                let bodies = [
                    format("reminder.growing.1", name), format("reminder.growing.2", name),
                    format("reminder.growing.3", name), format("reminder.growing.4", name),
                    format("reminder.growing.5", name), format("reminder.growing.6", name),
                    format("reminder.growing.7", name), format("reminder.growing.8", name),
                ]
                return (tr("reminder.title"), bodies[variant % bodies.count])
            case .wilting(let variant):
                let bodies = [
                    format("reminder.wilting.1", name), format("reminder.wilting.2", name),
                    format("reminder.wilting.3", name), format("reminder.wilting.4", name),
                ]
                return (tr("reminder.title.wilting"), bodies[variant % bodies.count])
            case .coverableMiss(let missed, let lastDate, let variant):
                let missedDay = missed.representativeInstant().formatted(.dateTime.weekday(.wide))
                let body = lastDate == date
                    ? [format("reminder.miss.today.1", missedDay, name), format("reminder.miss.today.2", missedDay, name)][variant % 2]
                    : [format("reminder.miss.date.1", missedDay, Journal.dateInYear(lastDate), name),
                       format("reminder.miss.date.2", missedDay, Journal.dateInYear(lastDate), name)][variant % 2]
                return (tr("reminder.title.miss"), body)
            }
        }

        static var nudgeTitle: String { tr("reminder.nudge.title") }
        static var nudgeBody: String { tr("reminder.nudge.body") }
    }

    enum Errors {
        static var storageTitle: String { tr("error.storage.title") }
        static var storageBody: String { tr("error.storage.body") }
    }

    #if DEBUG || BETA
    /// The beta-only measures screen and its counts-only summary (M6-T5, `OQ-31`); compiled out of App Store builds.
    enum Beta {
        static var settingsHeader: String { tr("beta.settings.header") }
        static var settingsRow: String { tr("beta.settings.row") }
        static var settingsFooter: String { tr("beta.settings.footer") }

        static var title: String { tr("beta.title") }
        static var intro: String { tr("beta.intro") }

        static var startHeader: String { tr("beta.start.header") }
        static var startUnknown: String { tr("beta.start.unknown") }
        static var activationTitle: String { tr("beta.activation.title") }
        static var activationDetail: String { tr("beta.activation.detail") }
        static var day7Title: String { tr("beta.day7.title") }
        static var day7Detail: String { tr("beta.day7.detail") }
        static var day30Title: String { tr("beta.day30.title") }
        static var day30Detail: String { tr("beta.day30.detail") }
        static var weeklyTitle: String { tr("beta.weekly.title") }
        static func weeklyDetail(weeks: Int) -> String {
            weeks == 0 ? tr("beta.weekly.detail.none") : format("beta.weekly.detail", weeks)
        }
        static func weeklyValue(_ mean: Double?) -> String {
            guard let mean else { return tr("beta.check.notYet") }
            return mean.formatted(.number.precision(.fractionLength(0...1)))
        }

        static var walksHeader: String { tr("beta.walks.header") }
        static var completedTitle: String { tr("beta.completed.title") }
        static var completedDetail: String { tr("beta.completed.detail") }
        static var honourTitle: String { tr("beta.honour.title") }
        static var honourDetail: String { tr("beta.honour.detail") }
        static var lookalikesTitle: String { tr("beta.lookalikes.title") }
        static var lookalikesDetail: String { tr("beta.lookalikes.detail") }
        static var savesTitle: String { tr("beta.saves.title") }
        static var savesDetail: String { tr("beta.saves.detail") }

        static var shareHeader: String { tr("beta.share.header") }
        static var shareFooter: String { tr("beta.share.footer") }
        static var share: String { tr("beta.share.button") }

        static func check(_ check: Measures.DayCheck) -> String {
            switch check {
            case .yes: tr("beta.check.yes")
            case .no: tr("beta.check.no")
            case .notYet: tr("beta.check.notYet")
            }
        }

        static func ofTotal(_ part: Int, _ whole: Int) -> String {
            format("beta.ofTotal", part, whole)
        }

        /// The text the Walker may share: counts only, one per line in a fixed order, with no Sightings, no Lookalikes,
        /// and no dates (`OQ-31`).
        static func summary(_ measures: MeasuresSnapshot, version: String) -> String {
            var lines = [format("beta.summary.title", version)]
            if let retention = measures.retention {
                lines += [
                    format("beta.summary.line", activationTitle, check(retention.activation)),
                    format("beta.summary.line", day7Title, check(retention.day7)),
                    format("beta.summary.line", day30Title, check(retention.day30)),
                    format("beta.summary.weeks", retention.weeksWithWalkedDay),
                    format("beta.summary.weekDays", retention.walkedDaysInThoseWeeks),
                ]
            } else {
                lines.append(tr("beta.summary.startUnknown"))
            }
            lines += [
                format("beta.summary.line", completedTitle, ofTotal(measures.completedWalks, measures.walksEnded)),
                format("beta.summary.line", honourTitle, ofTotal(measures.completedHonourWalks, measures.completedWalks)),
                format("beta.summary.line", lookalikesTitle, ofTotal(measures.sightingsWithLookalike, measures.sightings)),
                format("beta.summary.line", savesTitle, ofTotal(measures.streakFreezeSaves, measures.savableMisses)),
            ]
            return lines.joined(separator: "\n")
        }
    }
    #endif
}
