import SwiftUI

/// A date's day view: every Sighting that belongs to the date, grouped by Walk in time order, with the Favourite
/// Sighting marked, where the Walker can make another Sighting the Favourite (`JRNL-03`, `JRNL-06`, section 7.8).
///
/// Sightings of Unfinished Walks are listed too (`JRNL-05`).
struct JournalDayView: View {
    let controller: WalkController
    let date: LocalDate

    @State private var day: JournalIndex.Day?
    @State private var hasLoaded = false
    @ScaledMetric(relativeTo: .body) private var tileWidth: CGFloat = 150

    private var store: WalkStore { controller.store }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                if let day {
                    summary(day)
                    ForEach(day.walks.filter { !$0.sightings.isEmpty }) { walk in
                        walkSection(walk, in: day)
                    }
                } else if hasLoaded {
                    Text(L10n.Journal.nothingOnDate)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            .padding(20)
        }
        .navigationTitle(L10n.Journal.dayTitle(date))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("day.view")
        .reloading(from: store, reload)
    }

    private func summary(_ day: JournalIndex.Day) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.Journal.dateTitle(date))
                .font(Theme.headlineFont)
                .accessibilityAddTraits(.isHeader)
            FlowRow {
                if day.isWalkedDay {
                    Label(L10n.Journal.walkedDay, systemImage: "checkmark.seal.fill")
                        .foregroundStyle(Theme.grass)
                } else {
                    Label(L10n.Journal.notWalkedDay, systemImage: "circle.fill")
                        .labelStyle(SmallIconLabelStyle())
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            .font(.subheadline.weight(.semibold))
            .accessibilityIdentifier("day.status")
        }
    }

    private func walkSection(_ walk: JournalIndex.Walk, in day: JournalIndex.Day) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.Journal.walkHeading(startTime: walk.startTime))
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                FlowRow {
                    OutcomeBadge(outcome: walk.outcome)
                    if walk.isHonourWalk { HonourMark() }
                    if !walk.isInProgress {
                        Text(L10n.Journal.walkMinutes(walk.walkingSeconds, honour: walk.isHonourWalk))
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondaryText)
                            .padding(.vertical, 6)
                    }
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: tileWidth), spacing: 12, alignment: .top)], spacing: 16) {
                ForEach(walk.sightings) { sighting in
                    SightingTile(
                        controller: controller,
                        sighting: sighting,
                        isFavourite: day.favouriteSightingID == sighting.id,
                        canBeFavourite: day.isWalkedDay,
                        makeFavourite: { makeFavourite(sighting) }
                    )
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("day.walk")
    }

    private func reload() {
        day = try? store.journalDay(date)
        hasLoaded = true
    }

    private func makeFavourite(_ sighting: JournalIndex.Sighting) {
        guard let stored = try? store.sighting(id: sighting.id) else { return }
        try? store.chooseFavourite(stored, on: date, at: controller.now())
        AccessibilityNotification.Announcement(L10n.SightingDetail.isFavourite).post()
    }
}

/// One Sighting in the day view: its photo, which opens its detail screen, its Lookalike, and the Favourite star.
private struct SightingTile: View {
    let controller: WalkController
    let sighting: JournalIndex.Sighting
    let isFavourite: Bool
    let canBeFavourite: Bool
    let makeFavourite: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            NavigationLink(value: AppRoute.sighting(sighting.id)) {
                SightingThumbnail(
                    fileName: sighting.photoFileName,
                    photos: controller.photos,
                    accessibilityLabel: L10n.Journal.sightingAccessibility(lookalike: sighting.lookalike, capturedAt: sighting.capturedAt),
                    cornerRadius: 14,
                    maxPixelSize: 600
                )
                .overlay(alignment: .topLeading) {
                    if isFavourite {
                        Label(L10n.Journal.favouriteBadge, systemImage: "star.fill")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(.regularMaterial, in: Capsule())
                            .padding(8)
                            .accessibilityHidden(true)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityValue(isFavourite ? L10n.Journal.favouriteBadge : "")
            .accessibilityIdentifier("day.sighting")

            HStack(alignment: .top, spacing: 4) {
                VStack(alignment: .leading, spacing: 2) {
                    if sighting.lookalike.isEmpty {
                        Text(L10n.Journal.noLookalike)
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondaryText)
                    } else {
                        Text(sighting.lookalike)
                            .font(.subheadline.weight(.semibold))
                    }
                    Text(sighting.capturedAt, format: .dateTime.hour().minute())
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                if isFavourite {
                    Image(systemName: "star.fill")
                        .font(.title3)
                        .foregroundStyle(Theme.grass)
                        .frame(width: 44, height: 44)
                        .padding(.top, -10)
                        .padding(.trailing, -8)
                        .accessibilityLabel(L10n.SightingDetail.isFavourite)
                        .accessibilityIdentifier("day.isFavourite")
                } else if canBeFavourite {
                    Button(action: makeFavourite) {
                        Image(systemName: "star")
                            .font(.title3)
                            .foregroundStyle(Theme.grass)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .padding(.top, -10)
                    .padding(.trailing, -8)
                    .accessibilityLabel(L10n.SightingDetail.makeFavourite)
                    .accessibilityIdentifier("day.makeFavourite")
                }
            }
        }
    }
}
