import SwiftUI

/// Settings, so far: auto-save Sightings to Photos (`JRNL-10`) and the iCloud sync status (`SET-04`), in the order
/// section 7.11 gives. M5 adds the rest of `SET-01`.
struct SettingsView: View {
    let sync: SyncCoordinator
    let photoSaver: PhotoSaver

    @State private var photosSheet: PhotosSheet?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        List {
            Section {
                autoSaveRow
            } header: {
                Text(L10n.Settings.sightingsHeader)
            } footer: {
                Text(L10n.Settings.autoSaveFooter)
            }

            Section {
                SyncStatusRow(status: sync.status, lastSynced: sync.lastSyncedAt)
            } header: {
                Text(L10n.Settings.iCloudHeader)
            } footer: {
                Text(L10n.Settings.iCloudFooter)
            }
        }
        .navigationTitle(L10n.Settings.title)
        .task { await sync.refreshAccountStatus() }
        .photosAccessSheets($photosSheet) {
            Task { await turnOnAutoSave() }
        }
    }

    /// The auto-save switch; at accessibility text sizes it sits under its text so the text keeps the full width
    /// (`A11Y-02`).
    @ViewBuilder
    private var autoSaveRow: some View {
        let isOn = Binding(get: { photoSaver.isAutoSaveOn }, set: { setAutoSave($0) })
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 10) {
                autoSaveText
                Toggle(L10n.Settings.autoSaveTitle, isOn: isOn)
                    .labelsHidden()
                    .tint(Theme.grass)
                    .accessibilityIdentifier("settings.autoSave")
            }
            .padding(.vertical, 4)
        } else {
            Toggle(isOn: isOn) { autoSaveText }
                .tint(Theme.grass)
                .padding(.vertical, 4)
                .accessibilityIdentifier("settings.autoSave")
        }
    }

    private var autoSaveText: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L10n.Settings.autoSaveTitle)
            Text(L10n.Settings.autoSaveBody)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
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
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("settings.sync.body")
                if case .upToDate(let date?) = status {
                    Text(L10n.Sync.lastSynced(date))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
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
        case .waitingForNetwork, .notConfigured: .secondary
        case .unavailable: .orange
        }
    }
}
