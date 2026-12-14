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

            DialView(
                stations: vm.stationsForCurrentYear,
                selectedIndex: vm.currentStationIndex
            ) { index in
                await vm.tune(to: index)
            }
            .frame(maxWidth: .infinity)
            .opacity(vm.isPowered ? 1 : 0.3)

            Divider()

            NowPlayingInfoView(
                station: vm.currentStation,
                result: vm.nowPlaying,
                playback: vm.playback
            )

            controls
                .padding(.vertical, 20)

            if let url = vm.playback?.broadcast.audioURL {
                Text(url.absoluteString)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
            }
        }
    }

    // MARK: Controls row

    private var controls: some View {
        HStack(spacing: 48) {
            Button {
                Task { await vm.previousStation() }
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.title2)
            }
            .accessibilityLabel("Previous station")
            .disabled(!vm.isPowered || vm.stationsForCurrentYear.count <= 1)

            PowerButton(isPowered: vm.isPowered) {
                Task { await vm.togglePower() }
            }

            Button {
                Task { await vm.nextStation() }
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.title2)
            }
            .accessibilityLabel("Next station")
            .disabled(!vm.isPowered || vm.stationsForCurrentYear.count <= 1)
        }
        .foregroundStyle(.primary)
    }
}

// MARK: - PowerButton

private struct PowerButton: View {
    let isPowered: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(isPowered ? "ON" : "OFF")
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundStyle(isPowered ? Color.black : Color.secondary)
                .frame(width: 52, height: 52)
                .background(
                    Circle()
                        .fill(isPowered ? Color.yellow : Color(white: 0.2))
                )
                .overlay(
                    Circle()
                        .strokeBorder(Color(white: 0.4), lineWidth: 1)
                )
        }
        .accessibilityLabel(isPowered ? "Turn off" : "Turn on")
        .animation(.easeInOut(duration: 0.15), value: isPowered)
    }
}
