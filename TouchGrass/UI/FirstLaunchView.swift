import Observation
import SwiftUI

/// The first launch on a phone: before anything is created, the app looks for the Walker's existing Touch Grass
/// data in iCloud for up to 10 seconds, and restores it instead of starting fresh (`ONB-06`, M2-T7).
///
/// M5 joins this check to onboarding; until then a fresh start simply opens Home.
@Observable
final class FirstLaunch {
    enum Phase: Equatable {
        case checking
        case welcomeBack
        case done
    }

    private(set) var phase: Phase
    @ObservationIgnored private let defaults: UserDefaults
    static let doneKey = "TGFirstLaunchDone"

    /// A launch is a first launch until the check has run once, and only while the phone holds no data at all,
    /// so an app updated from an earlier version never runs it.
    init(store: WalkStore, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let isFirst = !defaults.bool(forKey: Self.doneKey) && (try? store.isEmpty()) == true
        phase = isFirst ? .checking : .done
        if !isFirst { defaults.set(true, forKey: Self.doneKey) }
    }

    func run(_ sync: SyncCoordinator) async {
        guard phase == .checking else { return }
        let result = await sync.checkForExistingData()
        if result == .found {
            phase = .welcomeBack
        } else {
            finish()
        }
    }

    func finish() {
        defaults.set(true, forKey: Self.doneKey)
        phase = .done
    }
}

struct FirstLaunchView: View {
    let firstLaunch: FirstLaunch
    let store: WalkStore
    @State private var walkCount = 0
    @State private var sightingCount = 0

    var body: some View {
        switch firstLaunch.phase {
        case .checking:
            checking
        case .welcomeBack:
            welcomeBack
        case .done:
            EmptyView()
        }
    }

    private var checking: some View {
        VStack(spacing: 20) {
            ProgressView()
                .controlSize(.large)
                .tint(Theme.grass)
            Text(L10n.FirstLaunch.checkingTitle)
                .font(Theme.headlineFont)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(L10n.FirstLaunch.checkingBody)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("firstLaunch.checking")
    }

    private var welcomeBack: some View {
        ActionScreen {
            VStack(spacing: 20) {
                Image(systemName: "arrow.down.heart")
                    .font(.system(size: 52, weight: .semibold))
                    .foregroundStyle(Theme.grass)
                    .frame(width: 104, height: 104)
                    .background(Theme.grass.opacity(0.12), in: Circle())
                    .accessibilityHidden(true)
                    .padding(.top, 48)
                Text(L10n.FirstLaunch.welcomeBackTitle)
                    .font(Theme.titleFont)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("firstLaunch.welcomeBack")
                Text(L10n.FirstLaunch.welcomeBackBody)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { tiles }
                    VStack(spacing: 12) { tiles }
                }
                .padding(.top, 8)
            }
            .padding(.horizontal, 24)
        } actions: {
            Button(L10n.FirstLaunch.continue) { firstLaunch.finish() }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("firstLaunch.continue")
        }
        // The counts grow while the restore carries on (`SYNC-08`).
        .task(id: store.revision) {
            walkCount = (try? store.allWalks().count) ?? 0
            sightingCount = (try? store.allSightings().count) ?? 0
        }
    }

    @ViewBuilder
    private var tiles: some View {
        StatTile(label: L10n.FirstLaunch.walks, value: walkCount, identifier: "firstLaunch.walks")
        StatTile(label: L10n.FirstLaunch.sightings, value: sightingCount, identifier: "firstLaunch.sightings")
    }
}
