import SwiftUI

/// The Journal's grid of every Sighting, newest first, including Sightings of Unfinished Walks (`JRNL-04`).
///
/// It reads only the app's own store and Sightings folder, never the Photos library (`JRNL-11`). Sightings that
/// arrived from iCloud before their photos show a placeholder until the photo downloads (`SYNC-08`).
/// The calendar arrives in M3 and becomes the Journal's main view (`JRNL-01`).
struct JournalView: View {
    let controller: WalkController
    let startWalk: () -> Void

    @State private var sightings: [Sighting] = []
    @State private var hasLoaded = false
    @ScaledMetric(relativeTo: .body) private var cellSize: CGFloat = 108

    private var store: WalkStore { controller.store }

    var body: some View {
        Group {
            if sightings.isEmpty && hasLoaded {
                emptyState
            } else {
                grid
            }
        }
        .navigationTitle(L10n.Journal.title)
        .navigationBarTitleDisplayMode(.large)
        .task(id: store.revision) { reload() }
    }

    private var grid: some View {
        ScrollView {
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
        sightings = (try? store.allSightings()) ?? []
        hasLoaded = true
    }
}

/// One square cell of the grid: the Sighting's photo, or a placeholder while it downloads.
struct SightingThumbnail: View {
    let fileName: String
    let photos: SightingPhotoStore
    let accessibilityLabel: String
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
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .contentShape(Rectangle())
            .accessibilityElement()
            .accessibilityLabel(accessibilityLabel)
            .accessibilityHint(fileName.isEmpty ? L10n.Journal.photoPending : "")
            .accessibilityAddTraits([.isImage, .isButton])
            .task(id: fileName) {
                guard !fileName.isEmpty else {
                    image = nil
                    return
                }
                let url = photos.url(for: fileName)
                // Thumbnails are made on each device from the stored photo (`OQ-21`).
                image = await Task.detached(priority: .userInitiated) { loadThumbnail(at: url, maxPixelSize: 400) }.value
            }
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
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }
}
