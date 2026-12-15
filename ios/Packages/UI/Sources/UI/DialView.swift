import SwiftUI
import Catalog

// MARK: - Band configuration

private struct DialBand {
    let min, max, minorStep: Double
    let majorEvery, labelEvery: Int
    let headerRight: String

    var range: Double { max - min }
    var tickCount: Int { Int((range / minorStep).rounded()) }

    func labelValue(tick i: Int) -> String? {
        guard i % labelEvery == 0 else { return nil }
        let v = min + Double(i) * minorStep
        return v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v)
    }

    // FM: 88–108 MHz, minor every 0.5 MHz, major every 5 minor, label every 20 minor (10 MHz)
    static let fm = DialBand(min: 88, max: 108, minorStep: 0.5,
                             majorEvery: 4, labelEvery: 4,
                             headerRight: "FM  87.5 — 108.0")

    // AM: 520–1700 kHz, minor every 50 kHz, major every 2 minor (100 kHz), label every 4 (200 kHz)
    static let am = DialBand(min: 520, max: 1700, minorStep: 50,
                             majorEvery: 2, labelEvery: 4,
                             headerRight: "AM  530 — 1700")
}

// MARK: - DialView

public struct DialView: View {
    let stations: [Station]
    let selectedIndex: Int
    let bandFilter: RadioViewModel.BandFilter
    let accentColor: Color
    var onTune: (Int) async -> Void

    @State private var displayIndex: Int

    // Figma-exact palette
    private let cRail      = Color(red: 60/255,  green: 64/255,  blue: 59/255)
    private let cMajor     = Color(red: 150/255, green: 154/255, blue: 140/255)
    private let cMinor     = Color(red: 91/255,  green: 96/255,  blue: 88/255)
    private let cIndicator = Color(red: 214/255, green: 72/255,  blue: 72/255)

    // Figma layout constants
    private let hPad: CGFloat      = 25
    private let railY: CGFloat     = 47
    private let majorH: CGFloat    = 15
    private let minorH: CGFloat    = 8
    private let indicatorH: CGFloat = 26
    private let viewH: CGFloat     = 72

    private var band: DialBand { bandFilter == .am ? .am : .fm }

    public init(
        stations: [Station],
        selectedIndex: Int,
        bandFilter: RadioViewModel.BandFilter,
        accentColor: Color,
        onTune: @escaping (Int) async -> Void
    ) {
        self.stations = stations
        self.selectedIndex = selectedIndex
        self.bandFilter = bandFilter
        self.accentColor = accentColor
        self.onTune = onTune
        self._displayIndex = State(initialValue: selectedIndex)
    }

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let sw = w - 2 * hPad

            ZStack(alignment: .topLeading) {
                // Header: TUNING (left) | band range (right)
                HStack {
                    Text("TUNING")
                        .font(EchoTheme.faceplateLabel(size: 9))
                        .foregroundStyle(cMajor)
                        .kerning(1.2)
                    Spacer()
                    Text(band.headerRight)
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(cMajor)
                }
                .padding(.horizontal, hPad)
                .frame(height: viewH, alignment: .top)
                .padding(.top, 9)

                // Rail + ticks + labels
                Canvas { ctx, _ in
                    drawScale(&ctx, sw: sw)
                }
                .frame(width: w, height: viewH)

                // Station markers (accent-colored ticks at real frequency positions)
                Canvas { ctx, _ in
                    drawStationMarkers(&ctx, sw: sw)
                }
                .frame(width: w, height: viewH)
                .allowsHitTesting(false)

                // Red tuning indicator at selected station's frequency
                indicatorBar(sw: sw)
                    .allowsHitTesting(false)

                // Subtle glass sheen
                LinearGradient(
                    colors: [.white.opacity(0.04), .clear],
                    startPoint: .top,
                    endPoint: .init(x: 0.5, y: 0.4)
                )
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(tapGesture(sw: sw))
        }
        .frame(height: viewH)
        .onChange(of: selectedIndex) { _, new in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                displayIndex = new
            }
        }
        .onChange(of: bandFilter) { _, _ in
            displayIndex = selectedIndex
        }
    }

    // MARK: Scale canvas

    private func drawScale(_ ctx: inout GraphicsContext, sw: CGFloat) {
        // Rail
        var rail = Path()
        rail.move(to: CGPoint(x: hPad, y: railY))
        rail.addLine(to: CGPoint(x: hPad + sw, y: railY))
        ctx.stroke(rail, with: .color(cRail), lineWidth: 2)

        let n = band.tickCount
        let pxPerTick = sw / CGFloat(n)

        for i in 0...n {
            let x = hPad + CGFloat(i) * pxPerTick
            let isMajor = i % band.majorEvery == 0
            let tickH = isMajor ? majorH : minorH
            let color = isMajor ? cMajor : cMinor
            let lw: CGFloat = isMajor ? 2 : 1

            var t = Path()
            t.move(to: CGPoint(x: x, y: railY - tickH))
            t.addLine(to: CGPoint(x: x, y: railY))
            ctx.stroke(t, with: .color(color), lineWidth: lw)

            if let label = band.labelValue(tick: i) {
                let txt = ctx.resolve(
                    Text(label)
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(cMajor)
                )
                ctx.draw(txt, at: CGPoint(x: x, y: railY + 11), anchor: .center)
            }
        }
    }

    // MARK: Station marker canvas

    private func drawStationMarkers(_ ctx: inout GraphicsContext, sw: CGFloat) {
        for station in stations {
            guard let freq = freqValue(station),
                  freq >= band.min, freq <= band.max else { continue }
            let x = xFor(freq: freq, sw: sw)
            var mk = Path()
            mk.move(to: CGPoint(x: x, y: railY - majorH))
            mk.addLine(to: CGPoint(x: x, y: railY))
            ctx.stroke(mk, with: .color(accentColor.opacity(0.6)), lineWidth: 1.5)
        }
    }

    // MARK: Red indicator bar

    @ViewBuilder
    private func indicatorBar(sw: CGFloat) -> some View {
        if displayIndex < stations.count,
           let freq = freqValue(stations[displayIndex]),
           freq >= band.min, freq <= band.max {
            let x = xFor(freq: freq, sw: sw)
            Rectangle()
                .fill(cIndicator)
                .frame(width: 2, height: indicatorH)
                .shadow(color: cIndicator.opacity(0.9), radius: 6)
                .shadow(color: cIndicator.opacity(0.5), radius: 2)
                .offset(x: x - 1, y: railY - indicatorH + 6)
        }
    }

    // MARK: Tap to tune

    private func tapGesture(sw: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onEnded { v in
                guard let idx = nearestStation(to: v.location.x, sw: sw),
                      idx != selectedIndex else { return }
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    displayIndex = idx
                }
                Task { await onTune(idx) }
            }
    }

    // MARK: Helpers

    private func xFor(freq: Double, sw: CGFloat) -> CGFloat {
        hPad + CGFloat((freq - band.min) / band.range) * sw
    }

    private func freqValue(_ station: Station) -> Double? {
        guard let f = station.frequency else { return nil }
        let parts = f.split(separator: " ", maxSplits: 1)
        guard parts.count == 2 else { return nil }
        return Double(parts[0])
    }

    private func nearestStation(to tapX: CGFloat, sw: CGFloat) -> Int? {
        var best: (index: Int, dist: CGFloat) = (-1, .infinity)
        for (i, s) in stations.enumerated() {
            guard let freq = freqValue(s), freq >= band.min, freq <= band.max else { continue }
            let d = abs(tapX - xFor(freq: freq, sw: sw))
            if d < best.dist { best = (i, d) }
        }
        return best.dist < 60 ? best.index : nil
    }
}
