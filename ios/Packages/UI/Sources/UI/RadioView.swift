import SwiftUI
import Catalog

// MARK: - RadioView

public struct RadioView: View {
    @State private var vm = RadioViewModel.shared

    public init() {}

    private var accentColor: Color { EchoTheme.backlight(for: vm.selectedYear) }

    public var body: some View {
        Group {
            switch vm.loadState {
            case .loading:
                ProgressView("Loading…")
                    .tint(EchoTheme.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(EchoTheme.faceplate.ignoresSafeArea())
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
            EchoTheme.faceplate.ignoresSafeArea()

            VStack(spacing: 0) {
                headerView
                yearStrip
                infoSection
                glassWindow
                mainControls
                presetButtons
                debugSection
                Spacer(minLength: 0)
            }
        }
        // Animate the entire screen when crossing the decade boundary
        .animation(.easeInOut(duration: 0.3), value: vm.selectedYear >= 1970)
        .sensoryFeedback(.impact(flexibility: .rigid, intensity: 0.7), trigger: vm.currentStationIndex)
    }

    // MARK: Header (Figma "Brand and source")

    private var headerView: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Brand block
            VStack(alignment: .leading, spacing: 2) {
                Text("ECHOSTATION")
                    .font(EchoTheme.faceplateLabel(size: 18))
                    .foregroundStyle(EchoTheme.textPrimary)
                    .kerning(2.2)

                Text("RADIO TIME MACHINE")
                    .font(.system(size: 9, weight: .regular, design: .monospaced))
                    .foregroundStyle(EchoTheme.textSecondary)
                    .kerning(0.5)
            }
            .padding(.horizontal, 24)
            .padding(.top, 6)
            .padding(.bottom, 8)

            // Divider
            Rectangle()
                .fill(EchoTheme.divider)
                .frame(height: 0.5)
                .padding(.horizontal, 24)

            // YEAR number + FM/AM badge
            HStack(alignment: .bottom, spacing: 0) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("YEAR")
                        .font(.system(size: 9, weight: .regular, design: .monospaced))
                        .foregroundStyle(EchoTheme.textSecondary)
                        .kerning(0.5)

                    Text(String(vm.selectedYear))
                        .font(.system(size: 28, weight: .bold, design: .monospaced))
                        .foregroundStyle(accentColor)
                        .kerning(-1)
                        .shadow(color: accentColor.opacity(0.8), radius: 10)
                        .shadow(color: accentColor.opacity(0.4), radius: 4)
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
                    .foregroundStyle(vm.bandFilter == .fm ? accentColor : EchoTheme.textSecondary)
                Text("•")
                    .foregroundStyle(EchoTheme.textSecondary)
                Text("AM")
                    .foregroundStyle(vm.bandFilter == .am ? accentColor : EchoTheme.textSecondary)
            }
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .kerning(0.3)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(EchoTheme.badgeBg)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(EchoTheme.divider, lineWidth: 0.5)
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
            accentColor: accentColor,
            stationYears: vm.yearsForCurrentStation
        ) { year in
            await vm.selectYear(year)
        }
        .background(EchoTheme.dialGlass)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(accentColor.opacity(0.25), lineWidth: 0.5)
        )
        .overlay(alignment: .top) {
            LinearGradient(
                colors: [.white.opacity(0.07), .clear],
                startPoint: .top,
                endPoint: .init(x: 0.5, y: 0.7)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .allowsHitTesting(false)
        }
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
        // Glass sheen — specular highlight along the top edge
        .overlay(alignment: .top) {
            LinearGradient(
                colors: [.white.opacity(0.09), .white.opacity(0.02), .clear],
                startPoint: .top,
                endPoint: .init(x: 0.5, y: 0.6)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .allowsHitTesting(false)
        }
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

    // MARK: Preset buttons (Figma 2003:8)

    private var presetButtons: some View {
        PresetButtonsView(
            presets: vm.presets,
            accentColor: accentColor,
            onSave: { vm.savePreset(at: $0) },  // returns Bool — true = blink
            onTune: { index in Task { await vm.tuneToPreset(at: index) } }
        )
    }

    // MARK: Main controls (Figma 2003:7)

    private var mainControls: some View {
        MainControlsView(
            isPowered: vm.isPowered,
            canGoPrev: vm.currentStationIndex > 0,
            canGoNext: vm.currentStationIndex < vm.stationsForCurrentYear.count - 1,
            accentColor: accentColor,
            volume: vm.volume,
            onPrev: { Task { await vm.previousStation() } },
            onPlay: { Task { await vm.togglePower() } },
            onNext: { Task { await vm.nextStation() } },
            onVolumeChange: { vm.volume = $0 },
            onRandom: { Task { await vm.randomStation() } },
            onScan: { Task { await vm.toggleScan() } },
            isScanning: vm.isScanning
        )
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

