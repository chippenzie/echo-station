import SwiftUI
import Catalog

// MARK: - RadioView

public struct RadioView: View {
    @State private var vm = RadioViewModel()

    public init() {}

    public var body: some View {
        Group {
            switch vm.loadState {
            case .loading:
                ProgressView("Loading…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failed(let error):
                ContentUnavailableView(
                    "Could not load catalog",
                    systemImage: "exclamationmark.triangle",
                    description: Text(error.localizedDescription)
                )
            case .ready:
                dialScreen
            }
        }
        .task { await vm.load() }
    }

    // MARK: Dial screen

    private var dialScreen: some View {
        VStack(spacing: 0) {
            YearStripView(
                years: vm.availableYears,
                selectedYear: $vm.selectedYear
            ) { year in
                await vm.selectYear(year)
            }

            Divider()

            dialBlock
                .frame(maxWidth: .infinity)
                .background(Color(white: 0.08))

            Divider()

            NowPlayingInfoView(
                station: vm.currentStation,
                result: vm.nowPlaying,
                playback: vm.playback
            )

            seekButtons
                .padding(.bottom, 20)
        }
    }

    private var dialBlock: some View {
        VStack(spacing: 0) {
            DialView(
                stations: vm.stationsForCurrentYear,
                selectedIndex: Binding(
                    get: { vm.currentStationIndex },
                    set: { _ in }  // mutations go through onTune
                )
            ) { index in
                await vm.tune(to: index)
            }
        }
    }

    private var seekButtons: some View {
        HStack(spacing: 48) {
            Button {
                Task { await vm.previousStation() }
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.title2)
            }
            .accessibilityLabel("Previous station")

            Button {
                Task { await vm.nextStation() }
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.title2)
            }
            .accessibilityLabel("Next station")
        }
        .padding(.top, 16)
        .foregroundStyle(.primary)
    }
}
