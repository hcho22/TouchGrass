import SwiftUI

/// A Sighting's detail screen, minimal version: the photo, its capture time, the Lookalike field, and delete.
///
/// The Lookalike saves as the Walker types, with no button, no suggestion, no validation message, and no
/// judgement of any kind (`SIGHT-07`, `SIGHT-08`, `SIGHT-09`, section 7.6). M3 completes this screen (`JRNL-08`).
struct SightingDetailView: View {
    let controller: WalkController
    let sightingID: UUID

    @Environment(\.dismiss) private var dismiss
    @State private var sighting: Sighting?
    @State private var lookalike = ""
    @State private var image: UIImage?
    @State private var isConfirmingDelete = false
    @FocusState private var isEditing: Bool

    private var store: WalkStore { controller.store }

    var body: some View {
        ScrollView {
            if let sighting {
                VStack(alignment: .leading, spacing: 20) {
                    photo(sighting)
                    Text(L10n.SightingDetail.capturedAt(sighting.capturedAt))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("sighting.capturedAt")
                    lookalikeField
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
        .task(id: store.revision) { reload() }
        .onDisappear(perform: save)
    }

    private func photo(_ sighting: Sighting) -> some View {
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
                image = await Task.detached(priority: .userInitiated) { loadThumbnail(at: url, maxPixelSize: 1600) }.value
            }
    }

    private var lookalikeField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.SightingDetail.lookalikeLabel)
                .font(.headline)
                .accessibilityHidden(true)
            TextField(L10n.SightingDetail.lookalikeLabel, text: $lookalike, axis: .vertical)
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
                .accessibilityIdentifier("sighting.lookalike")
                .onChange(of: lookalike) { _, text in
                    let capped = Lookalike.capped(text)
                    if capped != text {
                        lookalike = capped
                        return
                    }
                    save()
                }
                .onSubmit { isEditing = false }
        }
    }

    private func reload() {
        guard let current = try? store.sighting(id: sightingID) else {
            // Deleted here or on another device (`SIGHT-12`).
            if sighting != nil { dismiss() }
            sighting = nil
            return
        }
        sighting = current
        // A Lookalike changed on another device shows up, unless the Walker is typing here right now.
        if !isEditing, Lookalike.normalized(lookalike) != current.lookalike {
            lookalike = current.lookalike
        }
    }

    private func save() {
        guard let sighting, (try? store.sighting(id: sightingID)) != nil else { return }
        _ = try? store.setLookalike(lookalike, of: sighting, at: controller.now())
    }

    private func delete() {
        guard let sighting else { return }
        try? controller.deleteSighting(sighting)
        dismiss()
    }
}
