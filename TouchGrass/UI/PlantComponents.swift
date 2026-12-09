import SwiftUI

/// The Plant's picture for one look, from its image slot in the asset catalog (`PLANT-11`, `OQ-34`).
///
/// It sits on a soft round backdrop so the art reads the same in light and dark appearance, and VoiceOver reads the
/// Plant's name, Growth Stage, and Wilting state (`A11Y-01`).
struct PlantArtwork: View {
    let look: PlantLook
    let name: String?
    var size: CGFloat

    var body: some View {
        Image(look.assetName)
            .resizable()
            .scaledToFit()
            .padding(size * 0.08)
            .frame(width: size, height: size)
            .background(Theme.grass.opacity(0.1), in: Circle())
            .accessibilityElement()
            .accessibilityLabel(L10n.Plant.accessibility(name: name, look: look))
            .accessibilityAddTraits(.isImage)
            .accessibilityIdentifier("plant.art")
    }
}

/// The word "Wilting" beside a drooping drop, so Wilting never rests on colour alone (`A11Y-03`).
struct WiltingBadge: View {
    var body: some View {
        Label(L10n.Plant.wilting, systemImage: "drop.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.wilting)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Theme.wilting.opacity(0.14), in: Capsule())
            .accessibilityIdentifier("plant.wilting")
    }
}

/// How many Streak Freezes are held, 0 to 2: a blue snowflake for each one held and an empty dashed slot for the rest,
/// so the shape says it as well as the colour, and the slot meets the 3:1 contrast of a graphic (`FRZ-02`, `FRZ-10`,
/// `A11Y-03`).
struct FreezeMeter: View {
    let held: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<StreakFreezeRules.maximumHeld, id: \.self) { index in
                Image(systemName: index < held ? "snowflake" : "circle.dashed")
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(index < held ? Theme.frost : Theme.secondaryText)
            }
        }
        .accessibilityHidden(true)
    }
}

/// One of the Streak numbers, or the held Streak Freezes, on a card (`STRK-05`, `STRK-06`, `FRZ-10`).
struct ProgressTile<Value: View>: View {
    let label: String
    let accessibilityValue: String
    let identifier: String
    @ViewBuilder var value: Value

    var body: some View {
        VStack(spacing: 6) {
            value
                .frame(minHeight: 34)
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 8)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(accessibilityValue)
        .accessibilityIdentifier(identifier)
    }
}

extension ProgressTile where Value == AnyView {
    /// A tile showing a number, such as the Streak.
    static func number(_ number: Int, label: String, identifier: String) -> ProgressTile {
        ProgressTile(label: label, accessibilityValue: number.formatted(), identifier: identifier) {
            AnyView(
                Text(number, format: .number)
                    .font(.system(.title, design: .rounded, weight: .bold))
                    .monospacedDigit()
            )
        }
    }

    /// The held Streak Freezes as snowflakes (`FRZ-10`).
    static func freezes(_ held: Int, identifier: String) -> ProgressTile {
        ProgressTile(label: L10n.Plant.freezes, accessibilityValue: L10n.Plant.freezesAccessibility(held), identifier: identifier) {
            AnyView(FreezeMeter(held: held))
        }
    }
}

/// Lays tiles side by side, or one under the other when they do not fit, such as at the largest text sizes (`A11Y-02`).
struct TileRow<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 10) { content }
        } else {
            HStack(alignment: .top, spacing: 10) { content }
        }
    }
}

/// What a Streak Freeze confirmation asks the Walker (`FRZ-04`, `FRZ-06`).
enum FreezeQuestion: Identifiable, Equatable {
    /// Spend a held Streak Freeze to cover `date`, a missed date or one ahead.
    case spend(LocalDate, missedDate: Bool)
    /// Take back the advance Streak Freeze on `date`.
    case takeBack(LocalDate)

    var id: String {
        switch self {
        case .spend(let date, _): "spend.\(date)"
        case .takeBack(let date): "takeBack.\(date)"
        }
    }
}

extension View {
    /// Asks before every Streak Freeze spend or take-back, naming the date (`FRZ-04`); nothing is spent without it.
    func freezeConfirmation(_ question: Binding<FreezeQuestion?>, held: Int, perform: @escaping (FreezeQuestion) -> Void) -> some View {
        alert(title(question.wrappedValue), isPresented: Binding(
            get: { question.wrappedValue != nil },
            set: { if !$0 { question.wrappedValue = nil } }
        ), presenting: question.wrappedValue) { asked in
            switch asked {
            case .spend:
                Button(L10n.Freeze.spend) { perform(asked) }
                    .accessibilityIdentifier("freeze.confirm.spend")
            case .takeBack:
                Button(L10n.Freeze.takeBackConfirm) { perform(asked) }
                    .accessibilityIdentifier("freeze.confirm.takeBack")
            }
            Button(L10n.Common.notNow, role: .cancel) {}
                .accessibilityIdentifier("freeze.confirm.cancel")
        } message: { asked in
            switch asked {
            case .spend(_, let missedDate):
                Text(L10n.Freeze.confirmMessage(missedDate: missedDate, heldAfter: max(0, held - 1)))
            case .takeBack:
                Text(L10n.Freeze.takeBackMessage(alreadyHoldingMost: held >= StreakFreezeRules.maximumHeld))
            }
        }
    }

    private func title(_ question: FreezeQuestion?) -> String {
        switch question {
        case .spend(let date, _): L10n.Freeze.confirmTitle(date)
        case .takeBack(let date): L10n.Freeze.takeBackTitle(date)
        case nil: ""
        }
    }
}
