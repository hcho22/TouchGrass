#if DEBUG
import SwiftUI
import UIKit

/// Battery readings around each Walk, kept only in debug builds for the M1 field protocol (`BATT-02`).
enum FieldDiagnostics {
    private static let key = "TGFieldBattery"

    struct Battery {
        var start: Float?
        var end: Float?
    }

    static func walkStarted(_ id: UUID) { record(id, phase: "start") }
    static func walkEnded(_ id: UUID) { record(id, phase: "end") }

    static func battery(for id: UUID) -> Battery {
        let entry = (UserDefaults.standard.dictionary(forKey: key)?[id.uuidString] as? [String: Float]) ?? [:]
        return Battery(start: entry["start"], end: entry["end"])
    }

    private static func record(_ id: UUID, phase: String) {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let level = UIDevice.current.batteryLevel
        guard level >= 0 else { return }
        var all = UserDefaults.standard.dictionary(forKey: key) ?? [:]
        var entry = (all[id.uuidString] as? [String: Float]) ?? [:]
        entry[phase] = level
        all[id.uuidString] = entry
        UserDefaults.standard.set(all, forKey: key)
    }
}

/// A debug-only list of every Walk with the numbers the M1 field report asks for, and an export of each
/// Walk's motion records in the engine's fixture format. Developer-facing, so its text is not in the catalog.
struct FieldLogView: View {
    let controller: WalkController
    let sync: SyncCoordinator
    let scheduler: ReminderScheduler
    @Environment(\.dismiss) private var dismiss
    @State private var walks: [Walk] = []
    @State private var pending: [LocalNotificationRequest] = []
    @State private var exportURL: URL?
    @State private var exportError: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent { Text(verbatim: controller.motion.diagnosticName) } label: { Text(verbatim: "Motion source") }
                    LabeledContent { Text(verbatim: String(controller.motion.isAvailable)) } label: { Text(verbatim: "Activity available") }
                    LabeledContent { Text(verbatim: controller.motion.authorization.rawValue) } label: { Text(verbatim: "Motion authorization (OQ-08)") }
                        .accessibilityIdentifier("fieldLog.authorization")
                    LabeledContent { Text(verbatim: String(describing: CameraAuthorization.current)) } label: { Text(verbatim: "Camera authorization") }
                    LabeledContent { Text(verbatim: "\(UIDevice.current.model), iOS \(UIDevice.current.systemVersion)") } label: { Text(verbatim: "Device") }
                } header: {
                    Text(verbatim: "This iPhone")
                }

                Section {
                    LabeledContent { Text(verbatim: sync.transport.map { String(describing: type(of: $0)) } ?? "none") } label: { Text(verbatim: "Sync transport") }
                    LabeledContent { Text(verbatim: CloudSyncConfiguration.containerIdentifier ?? "-") } label: { Text(verbatim: "Container") }
                    LabeledContent { Text(verbatim: sync.account?.rawValue ?? "-") } label: { Text(verbatim: "iCloud account (M2 field protocol)") }
                        .accessibilityIdentifier("fieldLog.iCloudAccount")
                    LabeledContent { Text(verbatim: String(describing: sync.status)) } label: { Text(verbatim: "Sync status") }
                    LabeledContent { Text(verbatim: String(sync.pendingCount)) } label: { Text(verbatim: "Changes waiting to send") }
                    LabeledContent { Text(verbatim: sync.lastSyncedAt.map { $0.formatted(date: .abbreviated, time: .standard) } ?? "-") } label: { Text(verbatim: "Last synced") }
                    LabeledContent { Text(verbatim: "\((try? controller.store.allSightings().count) ?? 0)") } label: { Text(verbatim: "Sightings on this iPhone") }
                    Button { Task { await sync.syncNow() } } label: { Text(verbatim: "Sync now") }
                } header: {
                    Text(verbatim: "iCloud")
                }

                Section {
                    LabeledContent { Text(verbatim: scheduler.authorization.rawValue) } label: { Text(verbatim: "Notification permission") }
                        .accessibilityIdentifier("fieldLog.notifications")
                    LabeledContent { Text(verbatim: String((try? controller.store.doesNotWalkOnFoot()) ?? false)) } label: { Text(verbatim: "I don't walk on foot") }
                    if pending.isEmpty {
                        Text(verbatim: "Nothing scheduled.").foregroundStyle(.secondary)
                            .accessibilityIdentifier("fieldLog.reminders.none")
                    }
                    ForEach(pending, id: \.identifier) { request in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: "\(request.identifier) at \(Self.describe(request.trigger))").font(.footnote.monospaced())
                            Text(verbatim: request.title).font(.subheadline.weight(.semibold))
                            Text(verbatim: request.body).font(.subheadline)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("fieldLog.reminder")
                    }
                } header: {
                    Text(verbatim: "Reminders (M5 field protocol)")
                }

                Section {
                    if walks.isEmpty {
                        Text(verbatim: "No Walks yet.").foregroundStyle(.secondary)
                    }
                    ForEach(walks) { walk in
                        WalkRow(walk: walk, sightingCount: (try? controller.store.sightingCount(forWalk: walk.id)) ?? 0) {
                            Task { await export(walk) }
                        }
                    }
                } header: {
                    Text(verbatim: "Walks, newest first")
                } footer: {
                    Text(verbatim: "Walking time is shown to the second. Export shares the Walk's motion records as a fixture-format JSON file for the field report.")
                }
            }
            .navigationTitle(Text(verbatim: "Field log"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: { Text(verbatim: "Done") }
                }
            }
            .sheet(item: $exportURL) { url in
                ShareSheet(items: [url])
            }
            .alert(Text(verbatim: "Export failed"), isPresented: Binding(get: { exportError != nil }, set: { if !$0 { exportError = nil } })) {
                Button(role: .cancel) {} label: { Text(verbatim: "OK") }
            } message: {
                Text(verbatim: exportError ?? "")
            }
        }
        .onAppear { walks = (try? controller.store.allWalks()) ?? [] }
        .task {
            await scheduler.settle()
            pending = await scheduler.notifications.pendingRequests().sorted { $0.identifier < $1.identifier }
        }
    }

    private static func describe(_ trigger: LocalNotificationRequest.Trigger) -> String {
        switch trigger {
        case .calendar(let parts):
            String(format: "%04d-%02d-%02d %02d:%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0, parts.hour ?? 0, parts.minute ?? 0)
        case .after(let seconds):
            "+\(Int(seconds))s"
        }
    }

    private func export(_ walk: Walk) async {
        do {
            let end = walk.endTime ?? controller.now()
            let records = try await controller.motion.records(
                from: walk.startTime.addingTimeInterval(-WalkController.historyLookback),
                to: end.addingTimeInterval(WalkRules.idleEndSeconds)
            )
            let sightings = try controller.store.sightings(forWalk: walk.id)
            let recording = MotionRecording(
                summary: "Field recording of a Walk; add an expect block with the stopwatch walking time to use it as a fixture.",
                source: "device",
                walkStart: walk.startTime,
                now: end.timeIntervalSince(walk.startTime),
                records: MotionRecording.entries(for: records, walkStart: walk.startTime),
                sightings: sightings.map { $0.capturedAt.timeIntervalSince(walk.startTime) },
                device: UIDevice.current.model,
                systemVersion: UIDevice.current.systemVersion,
                recordedEndTime: walk.endTime?.timeIntervalSince(walk.startTime),
                recordedEndReason: walk.endReasonRawValue,
                recordedWalkingSeconds: walk.walkingSeconds,
                expect: nil
            )
            let url = FileManager.default.temporaryDirectory
                .appending(path: "walk-\(walk.startTime.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false).timeSeparator(.omitted).dateSeparator(.dash))).json")
            try MotionRecording.encoder.encode(recording).write(to: url, options: .atomic)
            exportURL = url
        } catch {
            exportError = String(describing: error)
        }
    }
}

private struct WalkRow: View {
    let walk: Walk
    let sightingCount: Int
    let export: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(verbatim: walk.startTime.formatted(date: .abbreviated, time: .standard)).font(.headline)
                Spacer()
                Text(verbatim: walk.outcomeRawValue ?? "in progress")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.secondary.opacity(0.15), in: Capsule())
            }
            Group {
                Text(verbatim: "Walking: \(Self.duration(walk.walkingSeconds)) (\(Int(walk.walkingSeconds)) s)")
                Text(verbatim: "Ended: \(walk.endTime.map { $0.formatted(date: .omitted, time: .standard) } ?? "-"), reason: \(walk.endReasonRawValue ?? "-")")
                Text(verbatim: "Elapsed: \(walk.endTime.map { Self.duration($0.timeIntervalSince(walk.startTime)) } ?? "-"), Sightings: \(sightingCount)")
                Text(verbatim: "Start date: \(walk.startDate) \(walk.startTimeZoneIdentifier)")
                Text(verbatim: "Battery: \(Self.battery(FieldDiagnostics.battery(for: walk.id)))")
            }
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(.secondary)
            Button(action: export) {
                Label { Text(verbatim: "Export motion records") } icon: { Image(systemName: "square.and.arrow.up") }
            }
            .font(.subheadline)
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    static func battery(_ battery: FieldDiagnostics.Battery) -> String {
        func percent(_ level: Float?) -> String { level.map { "\(Int(($0 * 100).rounded()))%" } ?? "-" }
        return "\(percent(battery.start)) -> \(percent(battery.end))"
    }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}
#endif
