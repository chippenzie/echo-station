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
        ZStack(alignment: .top) {
            faceplateColor.ignoresSafeArea()

            VStack(spacing: 0) {
                headerView
                yearStrip
                infoSection
                glassWindow
                controlsSection
                debugSection
                Spacer(minLength: 0)
            }
        }
        // Animate the entire screen when crossing the decade boundary
        .animation(.easeInOut(duration: 0.3), value: vm.selectedYear >= 1970)
    }

    // MARK: Header (Figma "Brand and source")

    private var headerPrimary: Color {
        colorScheme == .dark ? EchoTheme.needle : .black.opacity(0.75)
    }
    private var headerSecondary: Color {
        colorScheme == .dark ? EchoTheme.needle.opacity(0.4) : .black.opacity(0.35)
    }

    private var headerView: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Brand block
            VStack(alignment: .leading, spacing: 2) {
                Text("ECHOSTATION")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(headerPrimary)
                    .kerning(2.2)

                Text("RADIO TIME MACHINE")
                    .font(.system(size: 9, weight: .regular, design: .monospaced))
                    .foregroundStyle(headerSecondary)
                    .kerning(0.5)
            }
            .padding(.horizontal, 24)
            .padding(.top, 6)
            .padding(.bottom, 8)

            // Divider
            Rectangle()
                .fill(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.08))
                .frame(height: 0.5)
                .padding(.horizontal, 24)

            // YEAR number + FM/AM badge
            HStack(alignment: .bottom, spacing: 0) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("YEAR")
                        .font(.system(size: 9, weight: .regular, design: .monospaced))
                        .foregroundStyle(headerSecondary)
                        .kerning(0.5)

                    Text(String(vm.selectedYear))
                        .font(.system(size: 28, weight: .bold, design: .monospaced))
                        .foregroundStyle(headerPrimary)
                        .kerning(-1)
                        .contentTransition(.numericText())
                        .animation(.easeInOut(duration: 0.2), value: vm.selectedYear)
                }

                Spacer()

                bandBadge
                    .padding(.bottom, 2)
            }
            .padding(.horizontal, 24)
            .padding(.top, 6)
            .padding(.bottom, 10)
        }
    }

    private var bandBadge: some View {
        Button {
            Task { await vm.cycleBandFilter() }
        } label: {
            HStack(spacing: 4) {
                Text("FM")
                    .foregroundStyle(vm.bandFilter == .am ? headerSecondary : (vm.bandFilter == .fm ? accentColor : headerPrimary))
                Text("•")
                    .foregroundStyle(headerSecondary)
                Text("AM")
                    .foregroundStyle(vm.bandFilter == .fm ? headerSecondary : (vm.bandFilter == .am ? accentColor : headerPrimary))
            }
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .kerning(0.3)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(colorScheme == .dark ? Color(white: 0.14) : Color(white: 0.86))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(
                                colorScheme == .dark ? Color(white: 0.25) : Color(white: 0.68),
                                lineWidth: 0.5
                            )
                    )
            )
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.15), value: vm.bandFilter)
    }

    // MARK: Year strip

    private var yearStrip: some View {
        YearStripView(
            years: vm.availableYears,
            selectedYear: $vm.selectedYear,
            accentColor: accentColor
        ) { year in
            await vm.selectYear(year)
        }
        .background(EchoTheme.dialGlass)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(accentColor.opacity(0.25), lineWidth: 0.5)
        )
        .shadow(color: accentColor.opacity(0.15), radius: 8)
        .shadow(color: .black.opacity(0.4), radius: 6, y: 3)
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }

    // MARK: Glass window (station dial only)

    private var glassWindow: some View {
        DialView(
            stations: vm.stationsForCurrentYear,
            selectedIndex: vm.currentStationIndex,
            bandFilter: vm.bandFilter,
            accentColor: accentColor
        ) { index in
            await vm.tune(to: index)
        }
        .opacity(vm.isPowered ? 1 : 0.35)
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

    // MARK: LCD display

    private var infoSection: some View {
        LCDDisplayView(
            bandFilter: vm.bandFilter,
            station: vm.currentStation,
            isPowered: vm.isPowered,
            nowPlaying: vm.nowPlaying,
            playback: vm.playback
        )
        .padding(.top, 0)
        .padding(.bottom, 12)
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
