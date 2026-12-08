import SwiftUI

/// The Lookalike field, on the post-capture card and on every Sighting's detail screen (section 7.6).
///
/// Whatever the Walker types is saved as they type, with no button, no suggestion, no autocompletion, no
/// validation message, and no judgement of any kind (`SIGHT-07`, `SIGHT-08`, `SIGHT-09`). Clearing the field
/// clears the Lookalike.
struct LookalikeEditor: View {
    let controller: WalkController
    let sightingID: UUID
    /// The identifier UI tests find the field by.
    var identifier = "sighting.lookalike"
    /// Told when the Walker starts or stops typing, so a screen can make room for the keyboard.
    var editingChanged: (Bool) -> Void = { _ in }

    @State private var text = ""
    @State private var hasLoaded = false
    @FocusState private var isEditing: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var store: WalkStore { controller.store }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.SightingDetail.lookalikeLabel)
                .font(.headline)
                .accessibilityHidden(true)
            // At accessibility text sizes the placeholder could only show truncated, and the label above says the same, so
            // the field shows none (`A11Y-02`).
            TextField(
                text: $text,
                prompt: dynamicTypeSize.isAccessibilitySize ? nil : Text(L10n.SightingDetail.lookalikeLabel),
                axis: .vertical
            ) {
                Text(L10n.SightingDetail.lookalikeLabel)
            }
                .font(.title3)
                .lineLimit(1...4)
                .focused($isEditing)
                // Nothing may suggest or complete a Lookalike (`SIGHT-09`).
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .writingToolsBehavior(.disabled)
                .submitLabel(.done)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(minHeight: 52)
                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityLabel(L10n.SightingDetail.lookalikeLabel)
                .accessibilityIdentifier(identifier)
                .onChange(of: text) { _, newText in
                    let capped = Lookalike.capped(newText)
                    if capped != newText {
                        text = capped
                        return
                    }
                    save()
                }
                .onSubmit { isEditing = false }
        }
        .task(id: store.revision) { reload() }
        .onChange(of: isEditing) { _, editing in editingChanged(editing) }
        .onDisappear(perform: save)
    }

    private func reload() {
        guard let sighting = try? store.sighting(id: sightingID) else { return }
        // A Lookalike changed on another device shows up, unless the Walker is typing here right now.
        if !hasLoaded || (!isEditing && Lookalike.normalized(text) != sighting.lookalike) {
            text = sighting.lookalike
        }
        hasLoaded = true
    }

    private func save() {
        guard hasLoaded, let sighting = try? store.sighting(id: sightingID) else { return }
        _ = try? store.setLookalike(text, of: sighting, at: controller.now())
    }
}
