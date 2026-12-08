import SwiftUI
import UIKit

/// Settings: every item of `SET-01`, in the order section 7.11 gives: the reminder, the Plant's name, auto-save to
/// Photos, "I don't walk on foot", permissions, iCloud sync, privacy and about, and delete all data at the bottom.
struct SettingsView: View {
    let services: AppServices
    /// Opens scrolled to the iCloud sync status, as See why on the iCloud sync is off notice does (`OFF-03`).
    var showsICloudFirst = false

    @State private var reminder = ReminderSettings()
    @State private var plantName: String?
    @State private var declaration = false
    @State private var photosSheet: PhotosSheet?
    @State private var isNotificationsOffShown = false
    @State private var isDeleteShown = false
    /// Goes up whenever permissions may have changed, so their rows read them again.
    @State private var permissionsRevision = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase

    private var controller: WalkController { services.controller }
    private var store: WalkStore { controller.store }
    private var scheduler: ReminderScheduler { services.scheduler }
    private var photoSaver: PhotoSaver { services.photoSaver }

    var body: some View {
        ScrollViewReader { proxy in
            list
                .onAppear {
                    if showsICloudFirst { proxy.scrollTo(Self.iCloudSection, anchor: .top) }
                }
        }
    }

    private static let iCloudSection = "settings.iCloudSection"

    private var list: some View {
        List {
            reminderSection
            plantSection
            Section {
                autoSaveRow
            } header: {
                Text(L10n.Settings.sightingsHeader)
                    .foregroundStyle(Theme.secondaryText)
            } footer: {
                Text(L10n.Settings.autoSaveFooter)
                    .foregroundStyle(Theme.secondaryText)
            }
            declarationSection
            permissionsSection
            Section {
                SyncStatusRow(status: services.sync.status, lastSynced: services.sync.lastSyncedAt)
            } header: {
                Text(L10n.Settings.iCloudHeader)
                    .foregroundStyle(Theme.secondaryText)
            } footer: {
                Text(L10n.Settings.iCloudFooter)
                    .foregroundStyle(Theme.secondaryText)
            }
            .id(Self.iCloudSection)
            aboutSection
            #if DEBUG || BETA
            betaSection
            #endif
            Section {
                Button(role: .destructive) {
                    isDeleteShown = true
                } label: {
                    Label(L10n.Settings.deleteAll, systemImage: "trash")
                        .foregroundStyle(Theme.destructive)
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("settings.deleteAll")
            } footer: {
                Text(L10n.Settings.deleteAllFooter)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .navigationTitle(L10n.Settings.title)
        .reloading(from: store) { reload() }
        .task { await refreshPermissions() }
        .onChange(of: scenePhase) { _, phase in
            // The Walker may have changed a permission in the Settings app.
            if phase == .active { Task { await refreshPermissions() } }
        }
        .photosAccessSheets($photosSheet) {
            Task { await turnOnAutoSave() }
        }
        .sheet(isPresented: $isNotificationsOffShown) {
            ExplanationView(
                systemImage: "bell.slash",
                title: L10n.Settings.notificationsOffTitle,
                message: L10n.Settings.notificationsOffBody,
                primary: .init(title: L10n.Common.openSettings, identifier: "settings.notificationsOff.openSettings", perform: openAppSettings),
                secondary: .init(title: L10n.Common.close, identifier: "settings.notificationsOff.close") { isNotificationsOffShown = false }
            )
        }
        .sheet(isPresented: $isDeleteShown) {
            DeleteAllDataView(plantName: L10n.Plant.name(plantName), eraser: services.eraser)
        }
    }

    private func reload() {
        reminder = (try? store.reminderSettings()) ?? ReminderSettings()
        plantName = controller.plantName()
        declaration = (try? store.doesNotWalkOnFoot()) ?? false
    }

    private func refreshPermissions() async {
        await scheduler.refreshAuthorization()
        permissionsRevision += 1
    }

    // MARK: Reminder (`REM-02`, `PERM-04`)

    /// The reminder is shown as off while notifications are not allowed, whatever the Walker picked (`PERM-04`).
    private var isReminderOn: Bool { reminder.isEnabled && scheduler.authorization == .granted }

    private var reminderSection: some View {
        Section {
            switchRow(
                title: L10n.Settings.reminderTitle,
                detail: L10n.Settings.reminderBody,
                isOn: Binding(get: { isReminderOn }, set: { setReminder($0) }),
                identifier: "settings.reminder"
            )
            if isReminderOn {
                ReminderTimePicker(
                    minutes: Binding(get: { reminder.minutes }, set: { setReminderMinutes($0) }),
                    style: .compact
                )
                .frame(minHeight: 44)
                .accessibilityIdentifier("settings.reminder.time")
            }
            if scheduler.authorization == .denied {
                Button(L10n.Common.openSettings, action: openAppSettings)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("settings.reminder.openSettings")
            }
        } header: {
            Text(L10n.Settings.reminderHeader)
                .foregroundStyle(Theme.secondaryText)
        } footer: {
            Text(scheduler.authorization == .denied ? L10n.Settings.reminderDeniedFooter : L10n.Settings.reminderFooter)
                .foregroundStyle(Theme.secondaryText)
                .accessibilityIdentifier("settings.reminder.footer")
        }
    }

    private func setReminder(_ isOn: Bool) {
        let now = controller.now()
        guard isOn else {
            try? store.setReminderEnabled(false, at: now)
            return
        }
        Task {
            switch await scheduler.refreshAuthorization() {
            case .granted:
                try? store.setReminderEnabled(true, at: now)
            case .notDetermined:
                if await scheduler.requestAuthorization() == .granted {
                    try? store.setReminderEnabled(true, at: now)
                }
            case .denied:
                isNotificationsOffShown = true
            }
            permissionsRevision += 1
        }
    }

    private func setReminderMinutes(_ minutes: Int) {
        reminder.minutes = minutes
        try? store.setReminderMinutes(minutes, at: controller.now())
    }

    // MARK: Plant (`PLANT-01`)

    private var plantSection: some View {
        Section {
            NavigationLink {
                RenamePlantView(controller: controller)
            } label: {
                LabeledContent(L10n.Settings.plantName, value: L10n.Plant.name(plantName))
                    .frame(minHeight: 44)
            }
            .accessibilityIdentifier("settings.plantName")
        } header: {
            Text(L10n.Settings.plantHeader)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    // MARK: Auto-save (`JRNL-10`)

    /// The auto-save switch; at accessibility text sizes it sits under its text so the text keeps the full width
    /// (`A11Y-02`).
    private var autoSaveRow: some View {
        switchRow(
            title: L10n.Settings.autoSaveTitle,
            detail: L10n.Settings.autoSaveBody,
            isOn: Binding(get: { photoSaver.isAutoSaveOn }, set: { setAutoSave($0) }),
            identifier: "settings.autoSave"
        )
    }

    /// Turning auto-save on asks for add-only Photos access the first time, after an explanation, and stays off
    /// when access is denied (`PERM-05`).
    private func setAutoSave(_ isOn: Bool) {
        guard isOn else {
            Task { await photoSaver.setAutoSave(false) }
            return
        }
        switch photoSaver.access {
        case .notDetermined: photosSheet = .explanation
        case .denied: photosSheet = .autoSaveDenied
        case .granted: Task { await turnOnAutoSave() }
        }
    }

    private func turnOnAutoSave() async {
        if await photoSaver.setAutoSave(true) != .granted {
            photosSheet = .autoSaveDenied
        }
        permissionsRevision += 1
    }

    // MARK: "I don't walk on foot" (`SET-03`, `HON-07`)

    private var declarationSection: some View {
        Section {
            switchRow(
                title: L10n.Settings.declarationTitle,
                detail: nil,
                isOn: Binding(get: { declaration }, set: { isOn in
                    declaration = isOn
                    try? store.setDoesNotWalkOnFoot(isOn, at: controller.now())
                }),
                identifier: "settings.declaration"
            )
        } header: {
            Text(L10n.Settings.walkingHeader)
                .foregroundStyle(Theme.secondaryText)
        } footer: {
            Text(L10n.Settings.declarationFooter)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    // MARK: Permissions (`SET-02`)

    private var permissionsSection: some View {
        let _ = permissionsRevision
        return Section {
            PermissionRow(permission: .motion, status: motionStatus)
            PermissionRow(permission: .camera, status: cameraStatus)
            PermissionRow(permission: .notifications, status: notificationStatus)
            PermissionRow(permission: .photos, status: photosStatus)
        } header: {
            Text(L10n.Settings.permissionsHeader)
                .foregroundStyle(Theme.secondaryText)
        } footer: {
            Text(L10n.Settings.permissionsFooter)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    private var motionStatus: PermissionStatus {
        guard controller.motion.isAvailable else { return .unavailable }
        return switch controller.motion.authorization {
        case .authorized: .granted
        case .notDetermined: .notAsked
        case .denied, .restricted: .denied
        }
    }

    private var cameraStatus: PermissionStatus {
        switch CameraAuthorization.current {
        case .authorized: .granted
        case .notDetermined: .notAsked
        case .denied: .denied
        }
    }

    private var notificationStatus: PermissionStatus {
        switch scheduler.authorization {
        case .granted: .granted
        case .notDetermined: .notAsked
        case .denied: .denied
        }
    }

    private var photosStatus: PermissionStatus {
        switch photoSaver.access {
        case .granted: .granted
        case .notDetermined: .notAsked
        case .denied: .denied
        }
    }

    // MARK: Privacy and about

    private var aboutSection: some View {
        Section {
            Text(L10n.Settings.privacyBody)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 4)
                .accessibilityIdentifier("settings.privacy")
            LabeledContent(L10n.Settings.version, value: Self.version)
                .accessibilityIdentifier("settings.version")
        } header: {
            Text(L10n.Settings.aboutHeader)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    #if DEBUG || BETA
    /// The beta-only measures, in Debug and TestFlight builds only (`OQ-31`); App Store builds compile it out.
    private var betaSection: some View {
        Section {
            NavigationLink {
                BetaMeasuresView(controller: controller)
            } label: {
                Label(L10n.Beta.settingsRow, systemImage: "chart.bar.xaxis")
                    .frame(minHeight: 44)
            }
            .accessibilityIdentifier("settings.betaMeasures")
        } header: {
            Text(L10n.Beta.settingsHeader)
                .foregroundStyle(Theme.secondaryText)
        } footer: {
            Text(L10n.Beta.settingsFooter)
                .foregroundStyle(Theme.secondaryText)
        }
    }
    #endif

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return L10n.Settings.versionValue(short, build: build)
    }

    // MARK: Rows

    /// A switch beside its title and an optional line; at accessibility text sizes the switch sits under the text so
    /// the text keeps the full width (`A11Y-02`).
    @ViewBuilder
    private func switchRow(title: String, detail: String?, isOn: Binding<Bool>, identifier: String) -> some View {
        let text = VStack(alignment: .leading, spacing: 4) {
            Text(title)
            if let detail {
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 10) {
                text
                Toggle(title, isOn: isOn)
                    .labelsHidden()
                    .tint(Theme.grass)
                    .accessibilityIdentifier(identifier)
            }
            .padding(.vertical, 4)
        } else {
            Toggle(isOn: isOn) { text }
                .tint(Theme.grass)
                .padding(.vertical, 4)
                .accessibilityIdentifier(identifier)
        }
    }
}

// MARK: Permissions

/// The permissions Touch Grass ever asks for, each at the moment it is needed (`PRIV-01`).
nonisolated enum Permission: String {
    case motion
    case camera
    case notifications
    case photos

    var systemImage: String {
        switch self {
        case .motion: "figure.walk.motion"
        case .camera: "camera.fill"
        case .notifications: "bell.fill"
        case .photos: "photo.badge.plus"
        }
    }
}

nonisolated enum PermissionStatus: Equatable {
    case granted
    /// Not asked yet: Touch Grass asks at first use.
    case notAsked
    case denied
    /// The phone cannot record motion at all.
    case unavailable
}

/// One permission, whether it is granted, and a link to Touch Grass's page in the Settings app when it is off (`SET-02`).
private struct PermissionRow: View {
    let permission: Permission
    let status: PermissionStatus
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        VStack(alignment: .leading, spacing: 10) {
            layout {
                Image(systemName: permission.systemImage)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.grass)
                    .frame(minWidth: 28)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.Settings.permissionTitle(permission))
                    Text(L10n.Settings.permissionStatus(status, permission))
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // Granted is also said in words, so colour is never the only signal (`A11Y-03`).
                if status == .granted, !dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Theme.grass)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("settings.permission.\(permission.rawValue)")
            if status == .denied {
                Button(L10n.Common.openSettings, action: openAppSettings)
                    .buttonStyle(.borderless)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("settings.permission.\(permission.rawValue).openSettings")
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: Renaming the Plant

/// Renames the Plant: 1 to 24 characters, saved with Save, and synced to the Walker's other devices (`PLANT-01`,
/// `SET-06`).
private struct RenamePlantView: View {
    let controller: WalkController
    @State private var name = ""
    @State private var original: String?
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isFocused: Bool

    var body: some View {
        Form {
            Section {
                PlantNameField(name: $name, identifier: "rename.field")
                    .focused($isFocused)
                    .submitLabel(.done)
                    .onSubmit(save)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            } footer: {
                Text(L10n.Onboarding.nameHint(PlantName.isValid(name)))
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .navigationTitle(L10n.Settings.renameTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(L10n.Settings.renameSave, action: save)
                    .disabled(!canSave)
                    .accessibilityIdentifier("rename.save")
            }
        }
        .onAppear {
            original = controller.plantName()
            name = original ?? ""
            isFocused = true
        }
    }

    private var canSave: Bool {
        guard let normalized = PlantName.normalized(name) else { return false }
        return normalized != original
    }

    private func save() {
        guard canSave else { return }
        if (try? controller.store.namePlant(name, at: controller.now())) != nil { dismiss() }
    }
}

// MARK: Delete all data

/// Deleting all data asks the Walker to type the Plant's name first (`SET-05`, `OQ-28`).
private struct DeleteAllDataView: View {
    let plantName: String
    let eraser: DataEraser
    @State private var typed = ""
    @State private var isDeleting = false
    @State private var failed = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ActionScreen {
            VStack(spacing: 20) {
                Image(systemName: "trash")
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(Theme.destructive)
                    .frame(width: 104, height: 104)
                    .background(Theme.destructive.opacity(0.12), in: Circle())
                    .accessibilityHidden(true)
                    .padding(.top, 40)
                Text(L10n.Settings.deleteTitle)
                    .font(Theme.headlineFont)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("delete.title")
                Text(L10n.Settings.deleteBody)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.Settings.deletePrompt(plantName))
                        .font(.subheadline.weight(.semibold))
                    TextField(plantName, text: $typed)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .frame(minHeight: 52)
                        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .accessibilityLabel(L10n.Settings.deletePrompt(plantName))
                        .accessibilityIdentifier("delete.field")
                }
                if failed {
                    Text(L10n.Settings.deleteFailed)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, 24)
        } actions: {
            Button(role: .destructive, action: delete) {
                if isDeleting {
                    ProgressView()
                        .tint(.white)
                } else {
                    Text(L10n.Settings.deleteConfirm)
                }
            }
            .buttonStyle(DestructiveButtonStyle())
            .disabled(!PlantName.confirms(typed, name: plantName) || isDeleting)
            .accessibilityIdentifier("delete.confirm")
            Button(L10n.Common.cancel) { dismiss() }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(isDeleting)
                .accessibilityIdentifier("delete.cancel")
        }
        .interactiveDismissDisabled(isDeleting)
    }

    private func delete() {
        guard PlantName.confirms(typed, name: plantName) else { return }
        isDeleting = true
        Task {
            do {
                try await eraser.eraseEverything()
                dismiss()
            } catch {
                failed = true
            }
            isDeleting = false
        }
    }
}

/// The full-width capsule button for an action that deletes something.
struct DestructiveButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, 20)
            .background(Color(uiColor: .systemRed).opacity(isEnabled ? 1 : 0.4), in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(Capsule())
    }
}

/// Whether data is syncing, and when it is not, why and what that means (`SET-04`).
struct SyncStatusRow: View {
    let status: SyncStatus
    let lastSynced: Date?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // At accessibility text sizes the symbol sits above the text so the text keeps the full width (`A11Y-02`).
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 14))
        layout {
            Image(systemName: symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(tint)
                .frame(minWidth: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.Sync.title(status))
                    .font(.headline)
                    .accessibilityIdentifier("settings.sync.title")
                Text(L10n.Sync.body(status))
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
                    .accessibilityIdentifier("settings.sync.body")
                if case .upToDate(let date?) = status {
                    Text(L10n.Sync.lastSynced(date))
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settings.sync")
    }

    private var symbol: String {
        switch status {
        case .notConfigured: "icloud.slash"
        case .checking, .syncing: "arrow.triangle.2.circlepath.icloud"
        case .upToDate: "checkmark.icloud"
        case .waitingForNetwork: "icloud.and.arrow.up"
        case .unavailable: "exclamationmark.icloud"
        }
    }

    /// Colour is never the only signal: the symbol and the title say the same (`A11Y-03`).
    private var tint: Color {
        switch status {
        case .upToDate, .syncing, .checking: Theme.grass
        case .waitingForNetwork, .notConfigured: Theme.secondaryText
        case .unavailable: .orange
        }
    }
}
