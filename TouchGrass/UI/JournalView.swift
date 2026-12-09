import SwiftUI

/// The Journal: a month calendar of Walked days as its main view, and a grid of every Sighting one tap away
/// (`JRNL-01`, `JRNL-04`, section 7.8).
///
/// It reads only the app's own store and Sightings folder, never the Photos library (`JRNL-11`).
struct JournalView: View {
    let controller: WalkController
    let startWalk: () -> Void
    /// Opens a screen inside the Journal, such as a date's day view.
    let open: (AppRoute) -> Void

    enum Mode: String, CaseIterable, Identifiable {
        case calendar
        case grid
        var id: String { rawValue }
    }

    @State private var mode: Mode = .calendar
    @State private var index: JournalIndex = .empty
    @State private var sightings: [JournalIndex.Sighting] = []
    @State private var hasLoaded = false
    /// The date the calendar's panel shows; starts on the most recent Walked day (`JRNL-01`).
    @State private var selectedDate: LocalDate?

    private var store: WalkStore { controller.store }

    var body: some View {
        Group {
            if hasLoaded, index.isEmpty, sightings.isEmpty {
                emptyState
            } else {
                VStack(spacing: 0) {
                    modePicker
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)
                    switch mode {
                    case .calendar:
                        if hasLoaded {
                            TimelineView(.periodic(from: .now, by: 1)) { _ in
                                let progress = controller.walkerProgress()
                                let today = progress.today
                                JournalCalendarView(
                                    controller: controller,
                                    index: index,
                                    today: today,
                                    coveredDates: Set(progress.coveredDates.keys),
                                    selectedDate: Binding(
                                        get: { selectedDate ?? index.mostRecentWalkedDay ?? today },
                                        set: { selectedDate = $0 }
                                    ),
                                    open: open
                                )
                            }
                        }
                    case .grid:
                        SightingGrid(controller: controller, sightings: sightings)
                    }
                }
            }
        }
        .navigationTitle(L10n.Journal.title)
        .navigationBarTitleDisplayMode(.large)
        .reloading(from: store, reload)
    }

    /// One tap switches between the calendar and the grid (`JRNL-04`).
    private var modePicker: some View {
        Picker(L10n.Journal.modeLabel, selection: $mode) {
            Text(L10n.Journal.modeCalendar).tag(Mode.calendar)
            Text(L10n.Journal.modeGrid).tag(Mode.grid)
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("journal.mode")
    }

    private var emptyState: some View {
        ExplanationView(
            systemImage: "book.pages",
            title: L10n.Journal.emptyTitle,
            message: L10n.Journal.emptyBody,
            primary: .init(title: L10n.Journal.emptyStart, identifier: "journal.empty.start", perform: startWalk)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("journal.empty")
    }

    private func reload() {
        index = (try? store.journalIndex()) ?? .empty
        sightings = ((try? store.allSightings()) ?? []).map {
            JournalIndex.Sighting(id: $0.id, walkID: $0.walkID, capturedAt: $0.capturedAt, lookalike: $0.lookalike, photoFileName: $0.photoFileName)
        }
        hasLoaded = true
    }
}

/// The grid of every Sighting, newest first, including Sightings of Unfinished Walks (`JRNL-04`, `JRNL-05`).
///
/// Sightings that arrived from iCloud before their photos show a placeholder until the photo downloads (`SYNC-08`).
struct SightingGrid: View {
    let controller: WalkController
    let sightings: [JournalIndex.Sighting]
    @ScaledMetric(relativeTo: .body) private var cellSize: CGFloat = 108

    var body: some View {
        ScrollView {
            if sightings.isEmpty {
                Text(L10n.Journal.gridEmpty)
                    .font(.body)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(32)
                    .accessibilityIdentifier("journal.grid.empty")
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: cellSize, maximum: cellSize * 1.6), spacing: 3)], spacing: 3) {
                ForEach(sightings) { sighting in
                    NavigationLink(value: AppRoute.sighting(sighting.id)) {
                        SightingThumbnail(
                            fileName: sighting.photoFileName,
                            photos: controller.photos,
                            accessibilityLabel: L10n.Journal.sightingAccessibility(lookalike: sighting.lookalike, capturedAt: sighting.capturedAt)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("journal.sighting")
                }
            }
            .padding(.horizontal, 3)
        }
        .accessibilityIdentifier("journal.grid")
    }
}

/// One square cell of the grid: the Sighting's photo, or a placeholder while it downloads.
struct SightingThumbnail: View {
    let fileName: String
    let photos: SightingPhotoStore
    let accessibilityLabel: String
    var cornerRadius: CGFloat = 4
    var maxPixelSize = 400
    @State private var image: UIImage?

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    PhotoPlaceholder(isDownloading: fileName.isEmpty)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .contentShape(Rectangle())
            .accessibilityElement()
            .accessibilityLabel(accessibilityLabel)
            .accessibilityHint(fileName.isEmpty ? L10n.Journal.photoPending : "")
            .accessibilityAddTraits([.isImage, .isButton])
            .task(id: fileName) {
                image = await SightingImage.load(fileName: fileName, photos: photos, maxPixelSize: maxPixelSize)
            }
    }
}

/// Loads a Sighting's photo scaled down for display, through the shared `ThumbnailLoader`.
enum SightingImage {
    static func load(fileName: String, photos: SightingPhotoStore, maxPixelSize: Int) async -> UIImage? {
        guard !fileName.isEmpty else { return nil }
        // Thumbnails are made on each device from the stored photo (`OQ-21`).
        return await ThumbnailLoader.shared.thumbnail(at: photos.url(for: fileName), maxPixelSize: maxPixelSize)
    }
}

/// Stands in for a photo that is not on this phone yet.
struct PhotoPlaceholder: View {
    var isDownloading: Bool

    var body: some View {
        ZStack {
            Theme.cardBackground
            Image(systemName: isDownloading ? "icloud.and.arrow.down" : "photo")
                .font(.title2)
                .foregroundStyle(Theme.secondaryText)
                .accessibilityHidden(true)
        }
    }
}
