import SwiftUI

/// The Journal's main view: a month calendar where each Walked day shows its Favourite Sighting, with a panel under
/// it showing the selected date's Favourite Sighting large with its Lookalike (`JRNL-01`, section 7.8).
///
/// - It moves back to the first month that has a Walk and forward to the current month, never further (`JRNL-02`).
/// - Selecting a date that has Sightings opens its day view (`JRNL-03`).
/// - A date with only Unfinished Walks shows a small dot and is not shown as a Walked day (`JRNL-05`), a
///   Walked day whose Sightings were all deleted shows a leaf placeholder (`JRNL-07`, `OQ-18`), and a date a Streak
///   Freeze covers shows a frost mark (`FRZ-11`, `OQ-18`).
struct JournalCalendarView: View {
    let controller: WalkController
    let index: JournalIndex
    let today: LocalDate
    /// The dates a Streak Freeze covers, including dates ahead (`FRZ-11`).
    let coveredDates: Set<LocalDate>
    @Binding var selectedDate: LocalDate
    let open: (AppRoute) -> Void

    @State private var month: LocalDate?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var months: ClosedRange<LocalDate> {
        JournalCalendar.months(firstWalkDate: index.firstWalkDate, today: today)
    }

    private var shownMonth: LocalDate {
        let candidate = month ?? selectedDate.firstOfMonth
        return min(max(candidate, months.lowerBound), months.upperBound)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 12) {
                    monthHeader
                    MonthGridView(
                        month: shownMonth,
                        index: index,
                        today: today,
                        coveredDates: coveredDates,
                        selectedDate: selectedDate,
                        photos: controller.photos,
                        select: select
                    )
                }
                SelectedDatePanel(
                    controller: controller, date: selectedDate, day: index.day(selectedDate), today: today,
                    isCovered: coveredDates.contains(selectedDate), open: open
                )
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .accessibilityIdentifier("journal.calendar")
    }

    @ViewBuilder
    private var monthHeader: some View {
        if dynamicTypeSize.isAccessibilitySize {
            // The month gets the full width so its name never breaks mid-word (`A11Y-02`).
            VStack(spacing: 8) {
                monthTitle
                HStack {
                    previousButton
                    Spacer()
                    nextButton
                }
            }
        } else {
            HStack(spacing: 8) {
                previousButton
                monthTitle
                nextButton
            }
        }
    }

    private var monthTitle: some View {
        Text(L10n.Journal.monthTitle(shownMonth))
            .font(.system(.title3, design: .rounded, weight: .bold))
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("journal.month")
    }

    private var previousButton: some View {
        monthButton(systemImage: "chevron.left", label: L10n.Journal.previousMonth, identifier: "journal.previousMonth", offset: -1)
    }

    private var nextButton: some View {
        monthButton(systemImage: "chevron.right", label: L10n.Journal.nextMonth, identifier: "journal.nextMonth", offset: 1)
    }

    private func monthButton(systemImage: String, label: String, identifier: String, offset: Int) -> some View {
        let target = shownMonth.addingMonths(offset)
        let isEnabled = months.contains(target)
        return Button {
            month = target
        } label: {
            Image(systemName: systemImage)
                .font(.headline)
                .frame(width: 44, height: 44)
                .background(Theme.grass.opacity(isEnabled ? 0.12 : 0.05), in: Circle())
                .contentShape(Circle())
        }
        .disabled(!isEnabled)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }

    private func select(_ date: LocalDate) {
        selectedDate = date
        month = date.firstOfMonth
        if index.day(date)?.hasSightings == true {
            open(.day(date))
        }
    }
}

/// The month's dates in weeks, each Walked day showing its Favourite Sighting.
private struct MonthGridView: View {
    let month: LocalDate
    let index: JournalIndex
    let today: LocalDate
    let coveredDates: Set<LocalDate>
    let selectedDate: LocalDate
    let photos: SightingPhotoStore
    let select: (LocalDate) -> Void

    private let spacing: CGFloat = 6

    var body: some View {
        let calendar = Calendar.current
        let weeks = JournalCalendar.weeks(of: month, firstWeekday: calendar.firstWeekday)
        VStack(spacing: spacing) {
            HStack(spacing: spacing) {
                ForEach(Array(weekdaySymbols(calendar).enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.secondaryText)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                HStack(spacing: spacing) {
                    ForEach(Array(week.enumerated()), id: \.offset) { _, date in
                        if let date {
                            DayCell(
                                date: date,
                                day: index.day(date),
                                isToday: date == today,
                                isCovered: coveredDates.contains(date),
                                isSelected: date == selectedDate,
                                isFuture: date > today,
                                photos: photos,
                                select: { select(date) }
                            )
                        } else {
                            Color.clear
                                .aspectRatio(1, contentMode: .fit)
                                .frame(maxWidth: .infinity)
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
        }
        // The grid keeps seven columns at every text size, so its numbers stop growing at the largest sizes, while
        // each date's VoiceOver label says everything the cell shows (`A11Y-02`).
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func weekdaySymbols(_ calendar: Calendar) -> [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let start = calendar.firstWeekday - 1
        return Array(symbols[start...] + symbols[..<start])
    }
}

/// One date of the calendar.
private struct DayCell: View {
    let date: LocalDate
    let day: JournalIndex.Day?
    let isToday: Bool
    /// A Streak Freeze covers the date: it shows the frost mark (`FRZ-11`, `OQ-18`).
    let isCovered: Bool
    let isSelected: Bool
    let isFuture: Bool
    let photos: SightingPhotoStore
    let select: () -> Void

    @State private var image: UIImage?
    @Environment(\.colorScheme) private var colorScheme

    private var favourite: JournalIndex.Sighting? { day?.favouriteSighting }
    private var isWalkedDay: Bool { day?.isWalkedDay == true }
    /// A Walked day shows its Favourite Sighting's photo behind the date.
    private var hasPhoto: Bool { isWalkedDay && favourite != nil }

    var body: some View {
        Button(action: select) {
            // A clear square sets the size, so a photo of any shape fills the cell without stretching it.
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .background { background }
                .overlay {
                    VStack(spacing: 3) {
                        Text(date.day, format: .number)
                            .font(.system(.callout, design: .rounded, weight: isToday || isWalkedDay ? .bold : .medium))
                            .monospacedDigit()
                            .foregroundStyle(numberColor)
                            .padding(.horizontal, hasPhoto ? 6 : 0)
                            .padding(.vertical, hasPhoto ? 1 : 0)
                            // Over a photo the white number sits on its own dark backing, so no part of the photo, even a
                            // white one, lies directly behind it (`A11Y-03`).
                            .background(.black.opacity(hasPhoto ? 0.5 : 0), in: Capsule())
                        if day?.hasOnlyUnfinishedWalks == true {
                            Circle()
                                .fill(Color.secondary)
                                .frame(width: 6, height: 6)
                                .accessibilityHidden(true)
                        }
                    }
                }
                .overlay(alignment: .topLeading) {
                    // The Honour mark: a small, neutral badge in the corner of any date with an Honour Walk (`HON-06`).
                    if day?.hasHonourWalk == true {
                        Image(systemName: "hand.raised.fill")
                            // A fixed size keeps the mark in its corner, clear of the date number, at every text size.
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(Theme.secondaryText)
                            .frame(width: 15, height: 15)
                            .background(.background, in: Circle())
                            .padding(3)
                            .accessibilityHidden(true)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.primary, lineWidth: 2.5)
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("journal.day.\(date)")
        .task(id: favourite?.photoFileName) {
            guard let favourite else {
                image = nil
                return
            }
            image = await SightingImage.load(fileName: favourite.photoFileName, photos: photos, maxPixelSize: 200)
        }
    }

    @ViewBuilder
    private var background: some View {
        if isWalkedDay {
            if let favourite {
                ZStack {
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                    } else {
                        PhotoPlaceholder(isDownloading: favourite.photoFileName.isEmpty)
                    }
                    // With the date number's own backing, keeps the white number at 10:1 or more over any photo (`A11Y-03`).
                    Color.black.opacity(0.5)
                }
            } else {
                // A Walked day with no Sightings left: the leaf placeholder (`JRNL-07`, `OQ-18`).
                ZStack(alignment: .bottomTrailing) {
                    Theme.grass.opacity(colorScheme == .dark ? 0.3 : 0.18)
                    Image(systemName: "leaf.fill")
                        // A fixed size keeps the mark in its corner, clear of the date number, at every text size.
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.grass)
                        .padding(4)
                        .accessibilityHidden(true)
                }
            }
        } else if isCovered {
            // The frost mark: an icy cell with a snowflake, so colour is never the only sign (`A11Y-03`).
            ZStack(alignment: .topTrailing) {
                Theme.frost.opacity(isFuture ? 0.1 : 0.18)
                Image(systemName: "snowflake")
                    // A fixed size keeps the mark in its corner, clear of the date number, at every text size.
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Theme.frost)
                    .padding(4)
                    .accessibilityHidden(true)
            }
        } else if isToday {
            Theme.grass.opacity(0.12)
        } else {
            Theme.cardBackground.opacity(isFuture ? 0.4 : 1)
        }
    }

    private var numberColor: Color {
        if isWalkedDay { return hasPhoto ? .white : .primary }
        if isToday { return Theme.grass }
        return isFuture ? Color.secondary.opacity(0.6) : .primary
    }

    private var accessibilityLabel: String {
        var parts = [L10n.Journal.dateTitle(date)]
        if isToday { parts.append(L10n.Journal.today) }
        if isWalkedDay {
            parts.append(L10n.Journal.walkedDay)
            if let favourite {
                parts.append(L10n.Journal.favouriteAccessibility(favourite.lookalike.isEmpty ? nil : favourite.lookalike))
            } else {
                parts.append(L10n.Journal.noSightingsLeft)
            }
        } else if day?.hasOnlyUnfinishedWalks == true {
            parts.append(L10n.Journal.onlyUnfinished)
        }
        if day?.hasHonourWalk == true { parts.append(L10n.Journal.honourWalk) }
        if isCovered { parts.append(L10n.Journal.covered) }
        return parts.joined(separator: ", ")
    }
}

/// The selected date's Favourite Sighting, large, with its Lookalike (`JRNL-01`).
private struct SelectedDatePanel: View {
    let controller: WalkController
    let date: LocalDate
    let day: JournalIndex.Day?
    let today: LocalDate
    let isCovered: Bool
    let open: (AppRoute) -> Void

    @State private var image: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(L10n.Journal.dateTitle(date))
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("journal.panel.date")
                Spacer(minLength: 8)
            }
            statusBadge
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("journal.panel")
        .task(id: day?.favouriteSighting?.photoFileName) {
            guard let favourite = day?.favouriteSighting else {
                image = nil
                return
            }
            image = await SightingImage.load(fileName: favourite.photoFileName, photos: controller.photos, maxPixelSize: 1200)
        }
    }

    @ViewBuilder
    private var statusBadge: some View {
        if let day, day.isWalkedDay {
            FlowRow {
                Label(L10n.Journal.walkedDay, systemImage: "checkmark.seal.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.grass)
                if day.hasHonourWalk { HonourMark() }
            }
        } else if day?.hasOnlyUnfinishedWalks == true {
            FlowRow {
                Label(L10n.Journal.notWalkedDay, systemImage: "circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .labelStyle(SmallIconLabelStyle())
                if isCovered { coveredBadge }
            }
        } else if isCovered {
            coveredBadge
        }
    }

    private var coveredBadge: some View {
        Label(L10n.Journal.covered, systemImage: "snowflake")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.frost)
            .accessibilityIdentifier("journal.panel.covered")
    }

    @ViewBuilder
    private var content: some View {
        if let day, day.isWalkedDay, let favourite = day.favouriteSighting {
            Button {
                open(.day(date))
            } label: {
                VStack(alignment: .leading, spacing: 12) {
                    Color.clear
                        .aspectRatio(4 / 3, contentMode: .fit)
                        .overlay {
                            if let image {
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFill()
                            } else {
                                PhotoPlaceholder(isDownloading: favourite.photoFileName.isEmpty)
                            }
                        }
                        .overlay(alignment: .topLeading) {
                            Label(L10n.Journal.favouriteBadge, systemImage: "star.fill")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(.regularMaterial, in: Capsule())
                                .padding(10)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        lookalike(favourite)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.Journal.favouriteAccessibility(favourite.lookalike.isEmpty ? nil : favourite.lookalike))
            .accessibilityHint(L10n.Journal.openDayHint)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("journal.panel.favourite")
        } else if let day, day.isWalkedDay {
            message(L10n.Journal.noSightingsLeftBody, systemImage: "leaf.fill")
        } else if let day, day.hasSightings {
            message(L10n.Journal.unfinishedBody, systemImage: nil)
            Button(L10n.Journal.openDay) { open(.day(date)) }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("journal.panel.openDay")
        } else if day != nil {
            message(L10n.Journal.walkWithoutSightingsBody, systemImage: nil)
        } else if isCovered {
            message(L10n.Journal.coveredBody, systemImage: nil)
        } else {
            message(date == today ? L10n.Journal.nothingYetToday : L10n.Journal.nothingOnDate, systemImage: nil)
        }
    }

    private func lookalike(_ sighting: JournalIndex.Sighting) -> some View {
        Group {
            if sighting.lookalike.isEmpty {
                Text(L10n.Journal.noLookalike)
                    .font(.body)
                    .foregroundStyle(Theme.secondaryText)
            } else {
                Text(sighting.lookalike)
                    .font(.system(.title3, design: .rounded, weight: .semibold))
            }
        }
        .multilineTextAlignment(.leading)
        .accessibilityIdentifier("journal.panel.lookalike")
    }

    private func message(_ text: String, systemImage: String?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            if let systemImage {
                Image(systemName: systemImage)
                    .foregroundStyle(Theme.grass)
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(.body)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("journal.panel.message")
    }
}

/// A label whose icon is a small mark, such as the dot of a date with only Unfinished Walks.
struct SmallIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .center, spacing: 8) {
            configuration.icon
                .font(.system(size: 7))
            configuration.title
        }
    }
}
