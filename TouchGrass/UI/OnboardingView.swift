import Observation
import SwiftUI

/// The first launch on a phone: a welcome, the iCloud restore check, naming the Plant, picking a reminder time, and a
/// ready screen, ending on Home (section 7.1, M5-T1, M5-T2).
///
/// Nothing is saved until the Walker finishes: the Plant, the reminder time, and the onboarding date are written in one
/// save at the end, so a launch that is interrupted halfway starts onboarding again from the welcome.
@Observable
final class Onboarding {
    enum Step: Equatable {
        /// Explains the daily bar (`ONB-01`); the restore check runs behind it.
        case welcome
        /// The Walker moved on before the restore check answered; it answers within 10 seconds (`ONB-06`).
        case checking
        /// Existing data was found in iCloud: "Welcome back" with the Plant's name and Growth Stage (`ONB-06`).
        case welcomeBack
        case namePlant
        case reminder
        case ready
        case done
    }

    private(set) var step: Step
    /// The restore check's answer; `nil` until it has run.
    private(set) var restoreResult: RestoreCheck?
    /// Goes up each time onboarding starts again, so the restore check runs again.
    private(set) var generation = 0
    /// The name field, starting from an editable suggestion (`ONB-02`).
    var plantName: String
    /// The reminder time, as minutes after local midnight, preset to 8:00 (`ONB-03`, `OQ-24`).
    var reminderMinutes = ReminderRules.defaultMinutes
    /// What iOS answered when onboarding asked for notification permission (`PERM-04`).
    private(set) var notificationAnswer: NotificationAuthorization?
    /// Whether the Walker named a new Plant here, rather than getting theirs back from iCloud.
    private(set) var namesNewPlant = false

    @ObservationIgnored private let defaults: UserDefaults
    static let doneKey = "TGFirstLaunchDone"
    static let startedKey = "TGOnboardingStarted"

    /// A launch onboards while onboarding has never finished on this phone and the phone holds none of the account's
    /// data, or onboarding started and was interrupted. An app updated from a version before onboarding existed has
    /// data already and goes straight to Home.
    init(store: WalkStore, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        plantName = L10n.Onboarding.suggestedName(seed: Int.random(in: 0..<1_000))
        let isFirst = !defaults.bool(forKey: Self.doneKey)
            && (defaults.bool(forKey: Self.startedKey) || (try? store.isEmpty()) == true)
        if isFirst {
            step = .welcome
            defaults.set(true, forKey: Self.startedKey)
        } else {
            step = .done
            defaults.set(true, forKey: Self.doneKey)
        }
    }

    var isDone: Bool { step == .done }

    /// Whether the restore check has answered, or no check is needed; normal syncing starts after it (`ONB-06`).
    var hasCheckedICloud: Bool { step == .done || restoreResult != nil }

    /// Looks for the Walker's existing data in iCloud for up to 10 seconds (`ONB-06`).
    func runRestoreCheck(_ sync: SyncCoordinator) async {
        guard step != .done, restoreResult == nil else { return }
        let result = await sync.checkForExistingData()
        guard step != .done else { return }
        restoreResult = result
        if step == .checking { stepPastCheck() }
    }

    func continueFromWelcome() {
        if restoreResult == nil {
            step = .checking
        } else {
            stepPastCheck()
        }
    }

    private func stepPastCheck() {
        namesNewPlant = restoreResult != .found
        step = restoreResult == .found ? .welcomeBack : .namePlant
    }

    /// After "Welcome back": straight to the reminder when the Plant came back, or naming when only other data did.
    ///
    /// - Parameter savedMinutes: The reminder time the Walker picked on another device, which this one starts from.
    func continueFromWelcomeBack(hasPlant: Bool, savedMinutes: Int?) {
        if let savedMinutes { reminderMinutes = savedMinutes }
        namesNewPlant = !hasPlant
        step = hasPlant ? .reminder : .namePlant
    }

    /// Moves on once the name is 1 to 24 characters (`ONB-02`, `PLANT-01`).
    func submitPlantName() {
        guard PlantName.isValid(plantName) else { return }
        step = .reminder
    }

    /// Asks for notification permission; either answer moves on (`ONB-03`, `PERM-04`).
    func submitReminder(_ scheduler: ReminderScheduler) async {
        notificationAnswer = await scheduler.requestAuthorization()
        step = .ready
    }

    func back() {
        switch step {
        case .namePlant: step = restoreResult == .found ? .welcomeBack : .welcome
        case .reminder: step = namesNewPlant ? .namePlant : .welcomeBack
        default: break
        }
    }

    /// Saves the Plant, the reminder time, and the onboarding date, then opens Home (`ONB-05`, `ONB-08`).
    func finish(store: WalkStore, now: Date, timeZone: TimeZone) throws {
        try store.completeOnboarding(
            plantName: namesNewPlant ? plantName : nil,
            reminderMinutes: reminderMinutes,
            date: LocalDate(now, in: timeZone),
            at: now
        )
        defaults.set(true, forKey: Self.doneKey)
        defaults.removeObject(forKey: Self.startedKey)
        step = .done
    }

    /// Returns to the very first launch, after the Walker deleted all data (`SET-05`).
    func restart() {
        defaults.removeObject(forKey: Self.doneKey)
        defaults.set(true, forKey: Self.startedKey)
        restoreResult = nil
        notificationAnswer = nil
        namesNewPlant = false
        plantName = L10n.Onboarding.suggestedName(seed: Int.random(in: 0..<1_000))
        reminderMinutes = ReminderRules.defaultMinutes
        generation += 1
        step = .welcome
    }

    #if DEBUG
    /// Marks onboarding finished without showing it, for UI tests and screenshots of other screens.
    func skipForDebug() {
        defaults.set(true, forKey: Self.doneKey)
        defaults.removeObject(forKey: Self.startedKey)
        step = .done
    }
    #endif
}

struct OnboardingView: View {
    let onboarding: Onboarding
    let controller: WalkController
    let scheduler: ReminderScheduler

    var body: some View {
        Group {
            switch onboarding.step {
            case .welcome: WelcomeStep(onboarding: onboarding)
            case .checking: CheckingStep()
            case .welcomeBack: WelcomeBackStep(onboarding: onboarding, controller: controller)
            case .namePlant: NamePlantStep(onboarding: onboarding)
            case .reminder: ReminderStep(onboarding: onboarding, scheduler: scheduler)
            case .ready: ReadyStep(onboarding: onboarding, controller: controller)
            case .done: EmptyView()
            }
        }
        .transition(.opacity)
        .animation(.smooth(duration: 0.25), value: onboarding.step)
    }
}

// MARK: Steps

/// The welcome: the daily bar in plain words, and that the Plant grows when the Walker walks (`ONB-01`).
private struct WelcomeStep: View {
    let onboarding: Onboarding
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 132

    var body: some View {
        ActionScreen {
            VStack(spacing: 24) {
                PlantArtwork(look: PlantLook(stage: nil, isWilting: false), name: nil, size: min(heroSize, 180))
                    .padding(.top, 40)
                VStack(spacing: 10) {
                    Text(L10n.Onboarding.welcomeTitle)
                        .font(Theme.titleFont)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("onboarding.welcome")
                    Text(L10n.Onboarding.welcomeBody)
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                }
                VStack(alignment: .leading, spacing: 16) {
                    BarRow(systemImage: "figure.walk", title: L10n.Onboarding.barWalkTitle, detail: L10n.Onboarding.barWalkBody)
                    BarRow(systemImage: "timer", title: L10n.Onboarding.barMinutesTitle, detail: L10n.Onboarding.barMinutesBody)
                    BarRow(systemImage: "camera.fill", title: L10n.Onboarding.barSightingTitle, detail: L10n.Onboarding.barSightingBody)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                Text(L10n.Onboarding.welcomeGrow)
                    .font(.body.weight(.medium))
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 24)
        } actions: {
            Button(L10n.Common.continue) { onboarding.continueFromWelcome() }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("onboarding.welcome.continue")
        }
    }
}

/// One condition of the daily bar, beside its symbol.
private struct BarRow: View {
    let systemImage: String
    let title: String
    let detail: String
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 14))
        layout {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.grass)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Shown only when the Walker moves on before the restore check has answered (`ONB-06`).
private struct CheckingStep: View {
    var body: some View {
        VStack(spacing: 20) {
            ProgressView()
                .controlSize(.large)
                .tint(Theme.grass)
            Text(L10n.FirstLaunch.checkingTitle)
                .font(Theme.headlineFont)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(L10n.FirstLaunch.checkingBody)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("firstLaunch.checking")
    }
}

/// "Welcome back" with the Plant's name and Growth Stage, while the Journal keeps arriving (`ONB-06`, `SYNC-08`).
private struct WelcomeBackStep: View {
    let onboarding: Onboarding
    let controller: WalkController
    @State private var walkCount = 0
    @State private var sightingCount = 0
    @State private var plantName: String?
    @State private var hasPlant = false
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 132

    var body: some View {
        let progress = controller.walkerProgress()
        let look = PlantLook(progress: progress, hemisphere: .current)
        ActionScreen {
            VStack(spacing: 20) {
                PlantArtwork(look: look, name: plantName, size: min(heroSize, 180))
                    .padding(.top, 40)
                Text(L10n.FirstLaunch.welcomeBackTitle)
                    .font(Theme.titleFont)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("firstLaunch.welcomeBack")
                Text(hasPlant ? L10n.Onboarding.welcomeBackPlant(name: plantName, look: look) : L10n.Onboarding.welcomeBackNoPlant)
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("firstLaunch.welcomeBack.plant")
                Text(L10n.FirstLaunch.welcomeBackBody)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { tiles }
                    VStack(spacing: 12) { tiles }
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 24)
        } actions: {
            Button(L10n.Common.continue) {
                let saved = (try? controller.store.preferences())?.reminderMinutes
                onboarding.continueFromWelcomeBack(hasPlant: hasPlant, savedMinutes: saved)
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("firstLaunch.continue")
        }
        // The counts and the Plant follow the restore as it carries on (`SYNC-08`).
        .task(id: controller.store.revision) {
            walkCount = (try? controller.store.allWalks().count) ?? 0
            sightingCount = (try? controller.store.allSightings().count) ?? 0
            plantName = controller.plantName()
            hasPlant = (try? controller.store.plants().isEmpty) == false
        }
    }

    @ViewBuilder
    private var tiles: some View {
        StatTile(label: L10n.FirstLaunch.walks, value: walkCount, identifier: "firstLaunch.walks")
        StatTile(label: L10n.FirstLaunch.sightings, value: sightingCount, identifier: "firstLaunch.sightings")
    }
}

/// Naming the Plant, starting from an editable suggestion; Continue waits for a valid name (`ONB-02`, `PLANT-01`).
private struct NamePlantStep: View {
    @Bindable var onboarding: Onboarding
    @FocusState private var isFocused: Bool
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 120

    var body: some View {
        ActionScreen {
            VStack(spacing: 20) {
                StepHeader(back: onboarding.back)
                PlantArtwork(look: PlantLook(stage: nil, isWilting: false), name: PlantName.normalized(onboarding.plantName), size: min(heroSize, 160))
                Text(L10n.Onboarding.nameTitle)
                    .font(Theme.titleFont)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("onboarding.name")
                Text(L10n.Onboarding.nameBody)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                VStack(alignment: .leading, spacing: 8) {
                    PlantNameField(name: $onboarding.plantName, identifier: "onboarding.name.field")
                        .focused($isFocused)
                        .submitLabel(.continue)
                        .onSubmit { onboarding.submitPlantName() }
                    Text(L10n.Onboarding.nameHint(PlantName.isValid(onboarding.plantName)))
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .accessibilityIdentifier("onboarding.name.hint")
                }
            }
            .padding(.horizontal, 24)
        } actions: {
            Button(L10n.Common.continue) { onboarding.submitPlantName() }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!PlantName.isValid(onboarding.plantName))
                .accessibilityIdentifier("onboarding.name.continue")
        }
    }
}

/// The Plant's name field, used in onboarding and in Settings: it keeps to 24 characters as the Walker types.
struct PlantNameField: View {
    @Binding var name: String
    let identifier: String

    var body: some View {
        TextField(L10n.Onboarding.namePlaceholder, text: $name)
            .font(.title3.weight(.semibold))
            .onChange(of: name) { _, newName in
                let capped = PlantName.capped(newName)
                if capped != newName { name = capped }
            }
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(minHeight: 52)
            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .accessibilityLabel(L10n.Onboarding.nameFieldLabel)
            .accessibilityIdentifier(identifier)
    }
}

/// Picking the reminder time, preset to 8:00; Continue asks for notification permission (`ONB-03`, `PERM-04`).
private struct ReminderStep: View {
    @Bindable var onboarding: Onboarding
    let scheduler: ReminderScheduler
    @State private var isAsking = false

    var body: some View {
        ActionScreen {
            VStack(spacing: 20) {
                StepHeader(back: onboarding.back)
                StepIcon(systemImage: "bell.badge.fill")
                Text(L10n.Onboarding.reminderTitle)
                    .font(Theme.titleFont)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("onboarding.reminder")
                Text(L10n.Onboarding.reminderBody)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                ReminderTimePicker(minutes: $onboarding.reminderMinutes, style: .wheel)
                    .accessibilityIdentifier("onboarding.reminder.time")
            }
            .padding(.horizontal, 24)
        } actions: {
            Button(L10n.Common.continue) {
                isAsking = true
                Task {
                    await onboarding.submitReminder(scheduler)
                    isAsking = false
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(isAsking)
            .accessibilityIdentifier("onboarding.reminder.continue")
        }
    }
}

/// The last screen: motion and camera are asked for on the first Walk (`ONB-07`), then Home (`ONB-05`).
private struct ReadyStep: View {
    let onboarding: Onboarding
    let controller: WalkController
    @State private var failed = false
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 132

    var body: some View {
        let name = onboarding.namesNewPlant ? PlantName.normalized(onboarding.plantName) : controller.plantName()
        ActionScreen {
            VStack(spacing: 20) {
                PlantArtwork(look: PlantLook(progress: controller.walkerProgress(), hemisphere: .current), name: name, size: min(heroSize, 180))
                    .padding(.top, 40)
                Text(L10n.Onboarding.readyTitle)
                    .font(Theme.titleFont)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("onboarding.ready")
                Text(onboarding.namesNewPlant ? L10n.Onboarding.readySeed(name: name) : L10n.Onboarding.readyBack(name: name))
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                VStack(alignment: .leading, spacing: 16) {
                    BarRow(systemImage: "figure.walk.motion", title: L10n.Onboarding.readyPermissionsTitle, detail: L10n.Onboarding.readyPermissionsBody)
                    if onboarding.notificationAnswer == .denied {
                        BarRow(systemImage: "bell.slash", title: L10n.Onboarding.readyRemindersOffTitle, detail: L10n.Onboarding.readyRemindersOffBody)
                            .accessibilityIdentifier("onboarding.ready.remindersOff")
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                if failed {
                    Text(L10n.Onboarding.saveFailed)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, 24)
        } actions: {
            Button(L10n.Onboarding.readyStart) {
                do {
                    try onboarding.finish(store: controller.store, now: controller.now(), timeZone: controller.currentTimeZone())
                } catch {
                    failed = true
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("onboarding.ready.start")
        }
    }
}

/// A back chevron at the top of a step.
private struct StepHeader: View {
    let back: () -> Void

    var body: some View {
        HStack {
            Button(action: back) {
                Image(systemName: "chevron.backward")
                    .font(.title3.weight(.semibold))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(L10n.Onboarding.back)
            .accessibilityIdentifier("onboarding.back")
            Spacer()
        }
        .padding(.horizontal, -12)
        .padding(.top, 8)
    }
}

/// A symbol in a pale circle, the hero of a step without the Plant.
private struct StepIcon: View {
    let systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 48, weight: .semibold))
            .foregroundStyle(Theme.grass)
            .frame(width: 104, height: 104)
            .background(Theme.grass.opacity(0.12), in: Circle())
            .accessibilityHidden(true)
    }
}

/// The reminder time as hours and minutes, bound to minutes after local midnight.
struct ReminderTimePicker: View {
    enum Style { case wheel, compact }
    @Binding var minutes: Int
    let style: Style

    var body: some View {
        let picker = DatePicker(L10n.Settings.reminderTime, selection: date, displayedComponents: .hourAndMinute)
        switch style {
        case .wheel:
            picker
                .datePickerStyle(.wheel)
                .labelsHidden()
        case .compact:
            picker
                .datePickerStyle(.compact)
        }
    }

    /// Today at the picked time on the phone's clock; only its hour and minute matter.
    private var date: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
        } set: { newValue in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            minutes = ReminderRules.clampedMinutes((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
        }
    }
}
