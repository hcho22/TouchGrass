import Foundation
import Observation

/// Whether walking motion is being counted right now, as the Walk screen shows it (`WALK-17`).
enum MotionCountingState: Equatable {
    case counting
    case notCounting
    /// The motion records cannot be read right now, for example because motion access was turned off mid-Walk.
    case unavailable
    /// An Honour Walk counts elapsed time, which is always counting (`HON-08`).
    case elapsedTime
}

/// What tapping Start leads to (section 7.3).
enum StartReadiness: Equatable {
    /// A motion Walk starts at once (`WALK-01`).
    case ready
    /// An Honour Walk starts at once, because the declaration is on or the phone cannot record motion (`HON-01`).
    case readyForHonourWalk(StartRules.HonourReason)
    /// First Start: explain motion access, then show the system prompt (`PERM-01`).
    case needsMotionExplanation
    /// Motion access is denied (`PERM-02`, `HON-02`).
    case motionDenied
    /// iOS reports motion access as restricted, which includes Fitness Tracking turned off: handled like a denial
    /// (`OQ-08`, `HON-02`).
    case motionRestricted
    /// A Walk is already in progress (`WALK-02`).
    case walkInProgress
}

enum StreakFreezeError: Error, Equatable {
    case refused(SpendRefusal)
    case cannotTakeBack
}

/// An ended Walk, as the finish screen shows it (section 7.7).
struct FinishedWalk: Equatable, Identifiable {
    var id: UUID
    var result: WalkResult
    var walkingSeconds: TimeInterval
    var sightingCount: Int
    var endReason: WalkEndReason
    var startTime: Date
    var endTime: Date
    /// The date the Walk started on, which its outcome belongs to (`DAY-02`, `DAY-03`).
    var startDate: LocalDate?
    /// An Honour Walk counted elapsed time instead of walking minutes (`HON-03`).
    var isHonourWalk = false
}

/// Runs the Walk lifecycle: starting, live counting, rebuilding from stored motion records, Sightings,
/// finishing, and ending itself.
///
/// The Walk record is saved the moment it starts, and its walking minutes are always recomputed from the
/// phone's motion records for the Walk's whole time range, so nothing about a Walk depends on the app staying
/// alive (`WALK-14`).
@Observable
final class WalkController {
    @ObservationIgnored let store: WalkStore
    @ObservationIgnored let photos: SightingPhotoStore
    @ObservationIgnored let motion: MotionSource
    @ObservationIgnored let clock: AppClock
    /// Saves new Sightings to Photos while auto-save is on (`JRNL-10`); `nil` where Photos is not wired up.
    @ObservationIgnored let photoSaver: PhotoSaver?
    /// Schedules the in-Walk nudge (`REM-09`); `nil` where notifications are not wired up.
    @ObservationIgnored let notifications: LocalNotifications?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let timeZone: () -> TimeZone
    @ObservationIgnored private let timeZoneHistory: TimeZoneHistory
    @ObservationIgnored private var walkedDayCache: (key: WalkedDayKey, evaluation: WalkedDays.Evaluation)?
    @ObservationIgnored private var progressCache: (key: WalkedDayKey, progress: WalkerProgress)?
    @ObservationIgnored private let freezeNotices: StreakFreezeNotices
    @ObservationIgnored private var plantNameCache: (revision: Int, name: String?)?
    @ObservationIgnored private var lastNotedTimeZone: String?

    private(set) var activeWalk: Walk?
    private(set) var sightings: [Sighting] = []
    private(set) var evaluation: WalkingEngine.Evaluation = .empty
    /// The Honour Walk in progress at the last evaluation; `nil` for a motion Walk.
    private(set) var honourEvaluation: HonourWalkRules.Evaluation?
    private(set) var countingState: MotionCountingState = .notCounting
    private(set) var finishedWalk: FinishedWalk?
    private(set) var lastError: String?
    /// Goes up when the Walker dismisses a notice about an undone Streak Freeze, so Home reads the notices again.
    private(set) var noticeRevision = 0

    @ObservationIgnored private var historyRecords: [MotionRecord] = []
    @ObservationIgnored private var liveRecords: [MotionRecord] = []
    @ObservationIgnored private var historyAvailable = true
    /// Whether the Walk's records have been read at least once since it was started or restored.
    /// Until then nothing is evaluated, so a restored Walk can never be judged on an empty record list.
    @ObservationIgnored private var hasReadHistory = false
    @ObservationIgnored private var lastHistoryRead: ContinuousClock.Instant?
    @ObservationIgnored private var trackingTask: Task<Void, Never>?
    @ObservationIgnored private var isForeground = false

    /// Records are read from a little before the Walk started, so a stretch of walking that was already under
    /// way at the Start tap is seen (and clipped to the Start instant by the engine, `WALK-01`).
    static let historyLookback: TimeInterval = 60 * 60
    static let pendingFinishKey = "TGPendingFinishedWalkID"

    init(
        store: WalkStore,
        photos: SightingPhotoStore,
        motion: MotionSource,
        clock: AppClock = .system,
        photoSaver: PhotoSaver? = nil,
        notifications: LocalNotifications? = nil,
        defaults: UserDefaults = .standard,
        timeZone: @escaping () -> TimeZone = { .autoupdatingCurrent }
    ) {
        self.store = store
        self.photos = photos
        self.motion = motion
        self.clock = clock
        self.photoSaver = photoSaver
        self.notifications = notifications
        self.defaults = defaults
        self.timeZone = timeZone
        timeZoneHistory = TimeZoneHistory(defaults: defaults)
        freezeNotices = StreakFreezeNotices(defaults: defaults)
        store.accountObserver = { [weak self] in self?.storeAccountDidChange() }
    }

    // MARK: Derived state

    var progress: WalkProgress {
        guard let walk = activeWalk else { return WalkProgress(walkingSeconds: 0, sightingCount: 0) }
        if walk.isHonourWalk {
            // Elapsed time stands in for walking minutes (`HON-03`, `HON-08`).
            let elapsed = honourEvaluation?.elapsedSeconds ?? walk.walkingSeconds
            return WalkProgress(walkingSeconds: elapsed, sightingCount: sightings.count)
        }
        let seconds = countingState == .unavailable ? walk.walkingSeconds : evaluation.walkingSeconds
        return WalkProgress(walkingSeconds: seconds, sightingCount: sightings.count)
    }

    /// Both conditions of `WALK-09` are met, now or earlier in this Walk.
    var isBarMet: Bool {
        guard let walk = activeWalk else { return false }
        return walk.barMetAt != nil || progress.meetsBar
    }

    /// What the Finish confirmation must state, or `nil` when Finish needs no confirmation (`WALK-08`).
    var missingForCompletion: WalkProgress.Missing? {
        isBarMet ? nil : progress.missing
    }

    var startReadiness: StartReadiness {
        if activeWalk != nil { return .walkInProgress }
        let declaration = (try? store.doesNotWalkOnFoot()) ?? false
        switch StartRules.decide(declaration: declaration, motionAvailable: motion.isAvailable, authorization: motion.authorization) {
        case .motionWalk: return .ready
        case .honourWalk(let reason): return .readyForHonourWalk(reason)
        case .explainMotion: return .needsMotionExplanation
        case .motionDenied: return .motionDenied
        case .motionRestricted: return .motionRestricted
        }
    }

    /// Whether the Walk in progress is an Honour Walk, which counts elapsed time instead of walking motion (`HON-08`).
    var isHonourWalk: Bool { activeWalk?.isHonourWalk ?? false }

    func now() -> Date { clock.now() }

    /// The phone's current time zone, which decides the current date (`DAY-05`).
    func currentTimeZone() -> TimeZone { timeZone() }

    /// The time zones this phone has been in, as far as the app has seen them (`DAY-08`).
    var timeZoneTimeline: TimeZoneTimeline { timeZoneHistory.timeline }

    /// Notes the phone's current time zone, so a date a time-zone change jumps over is never missed (`DAY-08`).
    func noteTimeZone() {
        let zone = timeZone()
        guard zone.identifier != lastNotedTimeZone else { return }
        timeZoneHistory.record(zone, at: clock.now())
        lastNotedTimeZone = zone.identifier
    }

    /// Walked days, the current date, and missed dates right now (section 6.4).
    ///
    /// Recomputed from the Walk records whenever the records, the current date, or the time zones change; the
    /// result depends on nothing else, so Home can ask every second for next to nothing.
    func walkedDays() -> WalkedDays.Evaluation {
        noteTimeZone()
        let zone = timeZone()
        let now = clock.now()
        let key = WalkedDayKey(revision: store.progressRevision, today: LocalDate(now, in: zone), timeZone: zone.identifier)
        if let cached = walkedDayCache, cached.key == key { return cached.evaluation }
        let entries = (try? store.walkedDayEntries()) ?? []
        let evaluation = WalkedDays.evaluate(entries, now: now, currentTimeZone: zone, timeZones: timeZoneHistory.timeline)
        walkedDayCache = (key, evaluation)
        return evaluation
    }

    /// The Streak, Streak Freezes, Growth, and Wilting right now (sections 6.5 to 6.7).
    ///
    /// Recomputed from the Walk and Streak Freeze records whenever they change, the current date changes, or the time
    /// zone changes, and from nothing else: every value of the replay moves only at those moments (`DATA-03`).
    func walkerProgress() -> WalkerProgress {
        noteTimeZone()
        let zone = timeZone()
        let now = clock.now()
        let key = WalkedDayKey(revision: store.progressRevision, today: LocalDate(now, in: zone), timeZone: zone.identifier)
        if let cached = progressCache, cached.key == key { return cached.progress }
        let records = (try? store.progressRecords()) ?? (walks: [], spends: [])
        let progress = ProgressEngine.evaluate(
            walks: records.walks, spends: records.spends, now: now, currentTimeZone: zone, timeZones: timeZoneHistory.timeline
        )
        progressCache = (key, progress)
        freezeNotices.noteCovering(progress)
        return progress
    }

    private struct WalkedDayKey: Equatable {
        var revision: Int
        var today: LocalDate
        var timeZone: String
    }

    // MARK: Streak Freezes

    /// Spends a held Streak Freeze on `date`, after the Walker confirmed it (`FRZ-04`): a missed date before its
    /// deadline (`FRZ-05`) or the current date or one of the next 6 (`FRZ-06`). The spend belongs to the iCloud account
    /// the store shows and syncs like every other record.
    @discardableResult
    func spendStreakFreeze(on date: LocalDate) throws -> StreakFreezeSpend {
        if case .refused(let reason) = walkerProgress().checkSpend(on: date) { throw StreakFreezeError.refused(reason) }
        return try store.recordStreakFreezeSpend(covering: date, at: clock.now())
    }

    /// Takes back the advance Streak Freeze on `date`, before the date begins (`FRZ-06`).
    func takeBackStreakFreeze(on date: LocalDate) throws {
        guard let id = walkerProgress().spendToTakeBack(on: date), let spend = try store.streakFreezeSpend(id: id) else {
            throw StreakFreezeError.cannotTakeBack
        }
        try store.takeBack(spend, at: clock.now())
    }

    /// The dates this iPhone showed as covered whose Streak Freezes a merge undid, oldest first (`SYNC-06`, `OQ-38`).
    func undoneStreakFreezes() -> [(spendID: UUID, date: LocalDate)] {
        _ = noticeRevision
        return freezeNotices.notices(walkerProgress()).sorted { $0.date < $1.date }
    }

    func dismissUndoneStreakFreeze(_ spendID: UUID) {
        freezeNotices.dismiss(spendID)
        noticeRevision += 1
    }

    /// The Plant's name, or `nil` before the Walker has named it (`PLANT-01`). Read again only after the store changes.
    func plantName() -> String? {
        if let cached = plantNameCache, cached.revision == store.revision { return cached.name }
        let name = try? store.plants().first?.name
        plantNameCache = (store.revision, name)
        return name
    }

    // MARK: Launch and scene changes

    /// Loads a Walk in progress and any ended Walk whose finish screen the Walker has not seen yet.
    func restore() {
        noteTimeZone()
        do {
            if let walk = try store.inProgressWalk() {
                try adopt(walk)
            }
            if let id = defaults.string(forKey: Self.pendingFinishKey).flatMap(UUID.init(uuidString:)),
               let walk = try store.walk(id: id), !walk.isInProgress {
                finishedWalk = try finishedWalk(from: walk)
            }
        } catch {
            lastError = String(describing: error)
        }
    }

    /// Shows the Walks of the iCloud account the store now shows. A Walk in progress of the previous account stays
    /// on the device, hidden, and resumes when that account signs in again.
    private func storeAccountDidChange() {
        stopTracking()
        activeWalk = nil
        sightings = []
        historyRecords = []
        liveRecords = []
        evaluation = .empty
        countingState = .notCounting
        finishedWalk = nil
        restore()
        guard activeWalk != nil, isForeground else { return }
        startTracking()
        Task { await rebuild() }
    }

    /// Rebuilds the Walk from stored motion records and resumes live counting (`WALK-14`, `WALK-15`).
    func sceneDidBecomeActive() async {
        isForeground = true
        noteTimeZone()
        liveRecords = []
        guard activeWalk != nil else { return }
        await rebuild()
        startTracking()
    }

    /// Re-reads the Walk's motion records and re-evaluates it, ending it if it has ended itself.
    func rebuild() async {
        await refreshHistory()
        evaluate()
    }

    func sceneDidLeaveForeground() {
        isForeground = false
        stopTracking()
        if let walk = activeWalk, countingState != .unavailable {
            try? store.saveWalkingSnapshot(walk, walkingSeconds: progress.walkingSeconds)
        }
    }

    // MARK: Starting

    func requestMotionAccess() async -> StartReadiness {
        _ = await motion.requestAuthorization()
        return startReadiness
    }

    /// Starts a Walk at this instant (`WALK-01`): an Honour Walk while the declaration is on or the phone cannot
    /// record motion (`HON-01`, `HON-07`), a motion Walk otherwise.
    func startWalk() throws {
        let isHonourWalk: Bool
        switch startReadiness {
        case .ready: isHonourWalk = false
        case .readyForHonourWalk: isHonourWalk = true
        case .walkInProgress: throw WalkStoreError.walkAlreadyInProgress
        case .needsMotionExplanation, .motionDenied, .motionRestricted: return
        }
        let walk = try store.startWalk(at: clock.now(), timeZone: timeZone(), isHonourWalk: isHonourWalk)
        try adopt(walk)
        scheduleNudge(for: walk)
        #if DEBUG
        FieldDiagnostics.walkStarted(walk.id)
        #endif
        if isForeground {
            startTracking()
            Task { await rebuild() }
        }
    }

    // MARK: Finishing

    /// Ends the Walk because the Walker tapped Finish (`WALK-08`).
    /// The caller has already confirmed with the Walker when `missingForCompletion` is not `nil`.
    func finish() async {
        guard let walkID = activeWalk?.id else { return }
        await refreshHistory()
        // Re-evaluating first lets an automatic end that already happened win over the Finish tap (`WALK-06`).
        evaluate()
        guard let walk = activeWalk, walk.id == walkID else { return }
        endWalk(walk, at: clock.now(), reason: .finished, walkingSeconds: progress.walkingSeconds)
    }

    func acknowledgeFinish() {
        finishedWalk = nil
        defaults.removeObject(forKey: Self.pendingFinishKey)
    }

    // MARK: Sightings

    /// Stores a capture as a Sighting of the Walk in progress before anything shows it back (`SIGHT-05`).
    @discardableResult
    func addSighting(photo data: Data, capturedAt: Date) async throws -> Sighting {
        if !hasReadHistory { await refreshHistory() }
        evaluate()
        guard let walk = activeWalk else { throw WalkStoreError.walkAlreadyEnded }
        let id = UUID()
        let photos = self.photos
        let fileName = try await Task.detached(priority: .userInitiated) {
            try photos.save(data, id: id)
        }.value
        do {
            let sighting = try store.addSighting(id: id, toWalk: walk, capturedAt: capturedAt, photoFileName: fileName)
            if activeWalk?.id == walk.id {
                sightings.append(sighting)
                // A Sighting is what the nudge asks for, so it is no longer needed (`REM-09`).
                cancelNudge(for: walk.id)
                evaluate()
            }
            // Only a Sighting taken here, now, is auto-saved: never one from another device (`JRNL-10`, `OQ-22`).
            photoSaver?.autoSaveNewSighting(id: id, photoAt: photos.url(for: fileName), capturedAt: capturedAt)
            return sighting
        } catch {
            try? photos.delete(fileName: fileName)
            throw error
        }
    }

    func deleteSighting(_ sighting: Sighting) throws {
        let fileName = sighting.photoFileName
        try store.delete(sighting)
        try? photos.delete(fileName: fileName)
        sightings.removeAll { $0.id == sighting.id }
        evaluate()
    }

    // MARK: Counting

    private func adopt(_ walk: Walk) throws {
        activeWalk = walk
        sightings = try store.sightings(forWalk: walk.id)
        historyRecords = []
        liveRecords = []
        historyAvailable = true
        hasReadHistory = false
        evaluation = .empty
        countingState = walk.isHonourWalk ? .elapsedTime : .notCounting
        honourEvaluation = nil
        if !walk.isHonourWalk { motion.attach(toWalkStartingAt: walk.startTime) }
    }

    private func startTracking() {
        guard trackingTask == nil, let walk = activeWalk, isForeground else { return }
        // An Honour Walk records no motion data (`HON-03`); it only needs the clock to tick.
        if !walk.isHonourWalk {
            motion.startLiveUpdates { [weak self] record in
                self?.receiveLive(record)
            }
        }
        trackingTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let interval = self?.clock.tickInterval else { return }
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled, let self else { return }
                await self.tick()
            }
        }
    }

    private func stopTracking() {
        trackingTask?.cancel()
        trackingTask = nil
        motion.stopLiveUpdates()
    }

    private func tick() async {
        guard activeWalk != nil else { return }
        if let last = lastHistoryRead, ContinuousClock.now - last < motion.refreshInterval {
            evaluate()
        } else {
            await rebuild()
        }
    }

    private func receiveLive(_ record: MotionRecord) {
        guard activeWalk != nil else { return }
        liveRecords.append(record)
        evaluate()
    }

    private func refreshHistory() async {
        guard let walk = activeWalk else { return }
        guard !walk.isHonourWalk else {
            hasReadHistory = true
            lastHistoryRead = ContinuousClock.now
            return
        }
        let now = clock.now()
        do {
            let records = try await motion.records(from: walk.startTime.addingTimeInterval(-Self.historyLookback), to: now)
            guard activeWalk?.id == walk.id else { return }
            historyRecords = records
            historyAvailable = true
            hasReadHistory = true
        } catch {
            guard activeWalk?.id == walk.id else { return }
            historyAvailable = false
        }
        lastHistoryRead = ContinuousClock.now
    }

    /// Re-evaluates the Walk at the current time, ending it when it has ended itself.
    private func evaluate() {
        guard let walk = activeWalk else { return }
        if walk.isHonourWalk {
            evaluateHonourWalk(walk)
            return
        }
        guard historyAvailable else {
            // Without readable records nothing can be counted or ended; the Walk keeps its last snapshot.
            countingState = .unavailable
            return
        }
        guard hasReadHistory else { return }

        let now = clock.now()
        let result = WalkingEngine.evaluate(
            records: historyRecords + liveRecords,
            walkStart: walk.startTime,
            sightingTimes: sightings.map(\.capturedAt),
            now: now
        )
        evaluation = result
        countingState = result.isWalkingNow ? .counting : .notCounting

        if let end = result.automaticEnd {
            let counted = sightings.filter { $0.capturedAt <= end.detectedAt }.count
            endWalk(walk, at: end.endTime, reason: .noWalkingMotion, walkingSeconds: result.walkingSeconds, sightingCount: counted)
            return
        }

        do {
            if progress.meetsBar, walk.barMetAt == nil {
                try store.markBarMet(walk, at: now)
            }
            // Keep a snapshot of the walking time about once a minute, for the rare case the records become unreadable.
            if Int(result.walkingSeconds / 60) != Int(walk.walkingSeconds / 60) {
                try store.saveWalkingSnapshot(walk, walkingSeconds: result.walkingSeconds)
            }
        } catch {
            lastError = String(describing: error)
        }
    }

    private func endWalk(
        _ walk: Walk,
        at endTime: Date,
        reason: WalkEndReason,
        walkingSeconds: TimeInterval,
        sightingCount: Int? = nil
    ) {
        let result = WalkResult.classify(
            walkingSeconds: walkingSeconds,
            sightingCount: sightingCount ?? sightings.count,
            barMetEarlier: walk.barMetAt != nil
        )
        do {
            try store.end(walk, at: endTime, reason: reason, walkingSeconds: walkingSeconds, outcome: result.outcome)
        } catch {
            lastError = String(describing: error)
            return
        }
        #if DEBUG
        FieldDiagnostics.walkEnded(walk.id)
        #endif
        cancelNudge(for: walk.id)
        defaults.set(walk.id.uuidString, forKey: Self.pendingFinishKey)
        finishedWalk = FinishedWalk(
            id: walk.id,
            result: result,
            walkingSeconds: walkingSeconds,
            sightingCount: sightingCount ?? sightings.count,
            endReason: reason,
            startTime: walk.startTime,
            endTime: endTime,
            startDate: walk.localStartDate,
            isHonourWalk: walk.isHonourWalk
        )
        stopTracking()
        activeWalk = nil
        sightings = []
        historyRecords = []
        liveRecords = []
        evaluation = .empty
        honourEvaluation = nil
        countingState = .notCounting
    }

    // MARK: Honour Walks

    /// Evaluates an Honour Walk from its start, its Sightings, and the clock alone (`HON-03`), and ends it 2 hours after
    /// it started (`HON-04`).
    private func evaluateHonourWalk(_ walk: Walk) {
        let now = clock.now()
        let result = HonourWalkRules.evaluate(start: walk.startTime, sightingTimes: sightings.map(\.capturedAt), now: now)
        honourEvaluation = result
        countingState = .elapsedTime
        if let end = result.automaticEnd {
            endWalk(walk, at: end, reason: .timeLimit, walkingSeconds: result.elapsedSeconds, sightingCount: result.sightingCount)
            return
        }
        do {
            if let met = result.barMetAt, walk.barMetAt == nil {
                try store.markBarMet(walk, at: met)
            }
            if Int(result.elapsedSeconds / 60) != Int(walk.walkingSeconds / 60) {
                try store.saveWalkingSnapshot(walk, walkingSeconds: result.elapsedSeconds)
            }
        } catch {
            lastError = String(describing: error)
        }
    }

    // MARK: The in-Walk nudge (`REM-09`, `OQ-05`)

    /// Schedules one nudge for 11 minutes after the Walk started, in case no Sighting has been taken by then.
    private func scheduleNudge(for walk: Walk) {
        guard let notifications else { return }
        let fireAt = walk.startTime.addingTimeInterval(ReminderRules.nudgeDelay)
        let request = LocalNotificationRequest(
            identifier: ReminderRules.nudgeIdentifier(walkID: walk.id), kind: .nudge,
            title: L10n.Reminder.nudgeTitle, body: L10n.Reminder.nudgeBody,
            trigger: .after(clock.realInterval(until: fireAt))
        )
        Task { await notifications.add(request) }
    }

    private func cancelNudge(for walkID: UUID) {
        notifications?.removePending([ReminderRules.nudgeIdentifier(walkID: walkID)])
    }

    // MARK: Deleting all data

    /// Forgets the Walk in progress and any finish screen, after every record was deleted (`SET-05`).
    func forgetEverything() {
        if let walk = activeWalk { cancelNudge(for: walk.id) }
        stopTracking()
        activeWalk = nil
        sightings = []
        historyRecords = []
        liveRecords = []
        evaluation = .empty
        honourEvaluation = nil
        countingState = .notCounting
        finishedWalk = nil
        walkedDayCache = nil
        progressCache = nil
        plantNameCache = nil
        defaults.removeObject(forKey: Self.pendingFinishKey)
        freezeNotices.forgetAll()
        noticeRevision += 1
    }

    private func finishedWalk(from walk: Walk) throws -> FinishedWalk? {
        guard let outcome = walk.outcome, let reason = walk.endReason, let endTime = walk.endTime else { return nil }
        return FinishedWalk(
            id: walk.id,
            result: WalkResult.from(outcome: outcome, walkingSeconds: walk.walkingSeconds),
            walkingSeconds: walk.walkingSeconds,
            sightingCount: try store.sightingCount(forWalk: walk.id),
            endReason: reason,
            startTime: walk.startTime,
            endTime: endTime,
            startDate: walk.localStartDate,
            isHonourWalk: walk.isHonourWalk
        )
    }
}
