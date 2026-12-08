import SwiftUI

/// A Sighting's detail screen: the photo, its capture time, its Walk's outcome and any Honour mark, the Lookalike
/// editor, "Save to Photos", delete, and, when its date is a Walked day, "Make Favourite" (`JRNL-08`).
struct SightingDetailView: View {
    let controller: WalkController
    let photoSaver: PhotoSaver
    let sightingID: UUID

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var details: Details?
    @State private var image: UIImage?
    @State private var isConfirmingDelete = false
    @State private var isSaving = false
    @State private var toast: Toast?
    @State private var photosSheet: PhotosSheet?

    private var store: WalkStore { controller.store }

    /// What the screen shows about the Sighting and its Walk, read again after every change.
    private struct Details: Equatable {
        var sighting: JournalIndex.Sighting
        var walk: JournalIndex.Walk?
        var isWalkedDay: Bool
        var isFavourite: Bool
    }

    private struct Toast: Equatable, Identifiable {
        let id = UUID()
        var text: String
        var systemImage: String
    }

    var body: some View {
        ScrollView {
            if let details {
                VStack(alignment: .leading, spacing: 20) {
                    photo(details.sighting)
                    facts(details)
                    LookalikeEditor(controller: controller, sightingID: sightingID)
                    actions(details)
                }
                .padding(20)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(L10n.SightingDetail.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .destructive) {
                    isConfirmingDelete = true
                } label: {
                    Image(systemName: "trash")
                }
                .accessibilityLabel(L10n.Camera.delete)
                .accessibilityIdentifier("sighting.delete")
            }
        }
        .confirmationDialog(L10n.Camera.deleteTitle, isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button(L10n.Camera.deleteConfirm, role: .destructive, action: delete)
            Button(L10n.Camera.deleteCancel, role: .cancel) {}
        } message: {
            Text(L10n.Camera.deleteMessage)
        }
        .overlay(alignment: .bottom) {
            if let toast {
                ConfirmationToast(text: toast.text, systemImage: toast.systemImage)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: toast)
        .task(id: toast) {
            guard toast != nil else { return }
            try? await Task.sleep(for: .seconds(2.5))
            toast = nil
        }
        .photosAccessSheets($photosSheet) {
            Task {
                _ = await photoSaver.requestAccess()
                await saveToPhotos()
            }
        }
        .task(id: store.revision) { reload() }
    }

    // MARK: Content

    private func photo(_ sighting: JournalIndex.Sighting) -> some View {
        Color.clear
            .aspectRatio(3 / 4, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    PhotoPlaceholder(isDownloading: sighting.photoFileName.isEmpty)
                }
            }
            .overlay(alignment: .bottom) {
                if sighting.photoFileName.isEmpty {
                    Label(L10n.Journal.photoPending, systemImage: "icloud.and.arrow.down")
                        .font(.footnote.weight(.medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.regularMaterial, in: Capsule())
                        .padding(12)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .accessibilityElement()
            .accessibilityLabel(L10n.Journal.sightingAccessibility(lookalike: sighting.lookalike, capturedAt: sighting.capturedAt))
            .accessibilityAddTraits(.isImage)
            .accessibilityIdentifier("sighting.photo")
            .task(id: sighting.photoFileName) {
                guard !sighting.photoFileName.isEmpty else { return }
                let url = controller.photos.url(for: sighting.photoFileName)
                image = await ThumbnailLoader.shared.thumbnail(at: url, maxPixelSize: 1600)
            }
    }

    /// When it was taken, and the Walk it belongs to: its outcome, its date, and any Honour mark.
    private func facts(_ details: Details) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.SightingDetail.capturedAt(details.sighting.capturedAt))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("sighting.capturedAt")
            if let walk = details.walk {
                FlowRow {
                    OutcomeBadge(outcome: walk.outcome)
                    if walk.isHonourWalk { HonourMark() }
                }
                // Taken after midnight on a Walk that started the day before: it belongs to that day (`SIGHT-03`).
                if LocalDate(details.sighting.capturedAt, in: controller.currentTimeZone()) != walk.startDate {
                    Text(L10n.SightingDetail.belongsTo(walk.startDate))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("sighting.date")
                }
            }
        }
    }

    private func actions(_ details: Details) -> some View {
        VStack(spacing: 12) {
            if details.isWalkedDay {
                if details.isFavourite {
                    Label(L10n.SightingDetail.isFavourite, systemImage: "star.fill")
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(Theme.grass)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.grass.opacity(0.12), in: Capsule())
                        .accessibilityIdentifier("sighting.isFavourite")
                } else {
                    Button(action: makeFavourite) {
                        Label(L10n.SightingDetail.makeFavourite, systemImage: "star")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityIdentifier("sighting.makeFavourite")
                }
            }
            Button {
                tapSaveToPhotos()
            } label: {
                Label(L10n.SightingDetail.saveToPhotos, systemImage: "square.and.arrow.down")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(isSaving || details.sighting.photoFileName.isEmpty)
            .accessibilityIdentifier("sighting.saveToPhotos")
        }
        .padding(.top, 4)
    }

    // MARK: Actions

    private func reload() {
        guard let sighting = try? store.sighting(id: sightingID) else {
            // Deleted here or on another device (`SIGHT-12`).
            if details != nil { dismiss() }
            details = nil
            return
        }
        let index = (try? store.journalIndex()) ?? .empty
        let walk = (try? store.walk(id: sighting.walkID)).flatMap { $0 }
        let date = walk?.localStartDate
        let journalWalk = date.flatMap { index.day($0) }?.walks.first { $0.id == sighting.walkID }
        details = Details(
            sighting: JournalIndex.Sighting(
                id: sighting.id, walkID: sighting.walkID, capturedAt: sighting.capturedAt,
                lookalike: sighting.lookalike, photoFileName: sighting.photoFileName
            ),
            walk: journalWalk,
            isWalkedDay: date.flatMap { index.day($0)?.isWalkedDay } ?? false,
            isFavourite: index.isFavourite(sighting.id)
        )
    }

    private func makeFavourite() {
        guard let sighting = try? store.sighting(id: sightingID), let date = details?.walk?.startDate else { return }
        try? store.chooseFavourite(sighting, on: date, at: controller.now())
        AccessibilityNotification.Announcement(L10n.SightingDetail.isFavourite).post()
    }

    private func tapSaveToPhotos() {
        switch photoSaver.access {
        case .notDetermined: photosSheet = .explanation
        case .denied: photosSheet = .denied
        case .granted: Task { await saveToPhotos() }
        }
    }

    private func saveToPhotos() async {
        guard let details, !details.sighting.photoFileName.isEmpty else { return }
        isSaving = true
        defer { isSaving = false }
        let outcome = await photoSaver.save(
            photoAt: controller.photos.url(for: details.sighting.photoFileName),
            capturedAt: details.sighting.capturedAt
        )
        switch outcome {
        case .saved:
            toast = Toast(text: L10n.SightingDetail.savedToPhotos, systemImage: "checkmark.circle.fill")
            AccessibilityNotification.Announcement(L10n.SightingDetail.savedToPhotos).post()
        case .accessDenied:
            photosSheet = .denied
        case .failed:
            toast = Toast(text: L10n.SightingDetail.saveToPhotosFailed, systemImage: "exclamationmark.triangle.fill")
            AccessibilityNotification.Announcement(L10n.SightingDetail.saveToPhotosFailed).post()
        }
    }

    private func delete() {
        guard let sighting = try? store.sighting(id: sightingID) else { return }
        try? controller.deleteSighting(sighting)
        dismiss()
    }
}

/// A Walk's outcome in words and a symbol, never colour alone (`A11Y-03`).
struct OutcomeBadge: View {
    /// `nil` while the Walk is in progress.
    let outcome: WalkOutcome?

    var body: some View {
        Label(text, systemImage: symbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(outcome == .completed ? Theme.grass : .secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background((outcome == .completed ? Theme.grass : Color.secondary).opacity(0.12), in: Capsule())
            .accessibilityIdentifier("sighting.outcome")
    }

    private var text: String {
        switch outcome {
        case .completed: L10n.Journal.completedWalk
        case .unfinished: L10n.Journal.unfinishedWalk
        case nil: L10n.Journal.walkInProgress
        }
    }

    private var symbol: String {
        switch outcome {
        case .completed: "checkmark.seal.fill"
        case .unfinished: "figure.walk"
        case nil: "figure.walk.motion"
        }
    }
}

/// The small, neutral mark of an Honour Walk (`HON-06`); its copy never suggests the Walk counts for less.
struct HonourMark: View {
    var body: some View {
        Label(L10n.Journal.honourWalk, systemImage: "hand.raised.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.secondary.opacity(0.12), in: Capsule())
            .accessibilityIdentifier("sighting.honourMark")
    }
}

/// Lays its children out in a row, wrapping to further rows when they do not fit, such as badges at large text
/// sizes (`A11Y-02`).
struct FlowRow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let width = rows.map { $0.width }.max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: min(width, proposal.width ?? width), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.init(width: bounds.width, height: nil))
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: .init(width: min(size.width, bounds.width), height: size.height))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.init(width: width, height: nil))
            let needed = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if !current.indices.isEmpty, needed > width {
                rows.append(current)
                current = Row()
            }
            current.width = current.indices.isEmpty ? min(size.width, width) : current.width + spacing + size.width
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty { rows.append(current) }
        return rows
    }
}
