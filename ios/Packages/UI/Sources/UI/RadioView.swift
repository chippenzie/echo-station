import SwiftUI
import Catalog

// MARK: - RadioView

public struct RadioView: View {
    @State private var vm = RadioViewModel()
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    private var accentColor: Color { EchoTheme.backlight(for: vm.selectedYear) }
    private var faceplateColor: Color { EchoTheme.faceplate(for: colorScheme) }

    public var body: some View {
        Group {
            switch vm.loadState {
            case .loading:
                ProgressView("Loading…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(faceplateColor.ignoresSafeArea())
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
        ZStack {
            faceplateColor.ignoresSafeArea()

            VStack(spacing: 0) {
                brandingBar
                glassWindow
                infoSection
                controlsSection
                debugSection
                Spacer(minLength: 0)
            }
        }
        // Animate the entire screen when crossing the decade boundary
        .animation(.easeInOut(duration: 0.3), value: vm.selectedYear >= 1970)
    }

    // MARK: "ECHOSTATION" label bar

    private var brandingBar: some View {
        HStack {
            Text("ECHOSTATION")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(colorScheme == .dark ? .white.opacity(0.3) : .black.opacity(0.25))
                .kerning(2)

            Spacer()

            if let station = vm.currentStation {
                Text(station.format.uppercased())
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(accentColor.opacity(0.7))
                    .kerning(1.5)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 10)
    }

    // MARK: Glass window (year strip + dial)

    private var glassWindow: some View {
        VStack(spacing: 0) {
            YearStripView(
                years: vm.availableYears,
                selectedYear: $vm.selectedYear,
                accentColor: accentColor
            ) { year in
                await vm.selectYear(year)
            }

            // Thin backlit divider between year strip and dial
            Rectangle()
                .fill(accentColor.opacity(0.15))
                .frame(height: 0.5)

            DialView(
                stations: vm.stationsForCurrentYear,
                selectedIndex: vm.currentStationIndex,
                accentColor: accentColor
            ) { index in
                await vm.tune(to: index)
            }
            .opacity(vm.isPowered ? 1 : 0.35)
        }
        .background(EchoTheme.dialGlass)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(accentColor.opacity(0.25), lineWidth: 0.5)
        )
        // Soft backlight glow behind the glass
        .shadow(color: accentColor.opacity(0.2), radius: 12)
        .shadow(color: .black.opacity(0.5), radius: 8, y: 4)
        .padding(.horizontal, 20)
    }

    // MARK: Station info

    private var infoSection: some View {
        NowPlayingInfoView(
            station: vm.currentStation,
            result: vm.nowPlaying,
            playback: vm.playback
        )
        .padding(.top, 16)
    }

    // MARK: Controls row

    private var controlsSection: some View {
        HStack(spacing: 48) {
            Button {
                Task { await vm.previousStation() }
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.title2)
            }
            .foregroundStyle(colorScheme == .dark ? .white.opacity(0.7) : .black.opacity(0.6))
            .accessibilityLabel("Previous station")
            .disabled(!vm.isPowered || vm.currentStationIndex == 0)

            PowerButton(isPowered: vm.isPowered, accentColor: accentColor) {
                Task { await vm.togglePower() }
            }

            Button {
                Task { await vm.nextStation() }
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.title2)
            }
            .foregroundStyle(colorScheme == .dark ? .white.opacity(0.7) : .black.opacity(0.6))
            .accessibilityLabel("Next station")
            .disabled(!vm.isPowered || vm.currentStationIndex >= vm.stationsForCurrentYear.count - 1)
        }
        .padding(.top, 24)
        .padding(.bottom, 8)
    }

    // MARK: Debug URL

    private var debugSection: some View {
        Group {
            if let url = vm.playback?.broadcast.audioURL {
                Text(url.absoluteString)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(accentColor.opacity(0.35))
                    .lineLimit(2)
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
            }
        }
    }
}

// MARK: - PowerButton

private struct PowerButton: View {
    let isPowered: Bool
    let accentColor: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(isPowered ? "ON" : "OFF")
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(isPowered ? .black : .white.opacity(0.4))
                .frame(width: 52, height: 52)
                .background(
                    Circle()
                        .fill(isPowered ? accentColor : Color(white: 0.18))
                )
                .overlay(
                    Circle()
                        .strokeBorder(
                            isPowered ? accentColor.opacity(0.5) : Color(white: 0.3),
                            lineWidth: 1
                        )
                )
                .shadow(color: isPowered ? accentColor.opacity(0.5) : .clear, radius: 8)
        }
        .accessibilityLabel(isPowered ? "Turn off" : "Turn on")
        .animation(.easeInOut(duration: 0.15), value: isPowered)
    }
}
