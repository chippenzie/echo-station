import SwiftUI
import Catalog

// MARK: - Dial layout constants
// File-scoped so StationMarkerView (same file) can read them without coupling.

fileprivate enum DialL {
    static let height: CGFloat          = 100
    static let stationSpacing: CGFloat  = 110
    /// Y distance from glass top to the scale baseline.
    static let scaleLineY: CGFloat      = 60
    static let selectedTickH: CGFloat   = 30
    static let regularTickH: CGFloat    = 18
    static let minorTickH: CGFloat      = 7
    static let minorTickCount: Int      = 4
    /// Fixed height reserved below the scale line for labels.
    static let labelAreaH: CGFloat      = 40
}

// MARK: - DialView

/// Horizontal tuning scale. The needle is fixed at center; the scale
/// scrolls left/right under it. Drag release snaps to the nearest station.
public struct DialView: View {
    let stations: [Station]
    /// Source of truth from parent (e.g. seek buttons). Drives .onChange sync.
    let selectedIndex: Int
    /// Backlight accent color — amber (1960s) or blue (1970s).
    let accentColor: Color
    var onTune: (Int) async -> Void

    /// Drives the visual position immediately on drag end, independent of async onTune.
    @State private var displayIndex: Int
    @State private var dragOffset: CGFloat = 0

    private typealias L = DialL

    public init(
        stations: [Station],
        selectedIndex: Int,
        accentColor: Color,
        onTune: @escaping (Int) async -> Void
    ) {
        self.stations = stations
        self.selectedIndex = selectedIndex
        self.accentColor = accentColor
        self.onTune = onTune
        self._displayIndex = State(initialValue: selectedIndex)
    }

    public var body: some View {
        GeometryReader { geo in
            // .topLeading ensures the HStack starts at origin (0,0) so the
            // .offset(x: markerOffset) arithmetic lands correctly.
            ZStack(alignment: .topLeading) {
                EchoTheme.dialGlass

                // Scale baseline + minor ticks (behind station content)
                Canvas { ctx, size in
                    drawScale(ctx: &ctx, size: size)
                }

                stationMarkers(centerX: geo.size.width / 2)
                needle(width: geo.size.width)

                // Subtle glass sheen at top
                LinearGradient(
                    colors: [.white.opacity(0.05), .clear],
                    startPoint: .top,
                    endPoint: .init(x: 0.5, y: 0.35)
                )
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(dragGesture)
        }
        .frame(height: L.height)
        .clipped()
        .onChange(of: selectedIndex) { _, new in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                displayIndex = new
                dragOffset = 0
            }
        }
    }

    // MARK: Canvas scale

    private func drawScale(ctx: inout GraphicsContext, size: CGSize) {
        let scaleY = L.scaleLineY
        let centerX = size.width / 2

        // Horizontal baseline
        var base = Path()
        base.move(to: CGPoint(x: 0, y: scaleY))
        base.addLine(to: CGPoint(x: size.width, y: scaleY))
        ctx.stroke(base, with: .color(accentColor.opacity(0.25)), lineWidth: 0.5)

        // Minor ticks between each pair of stations
        guard stations.count > 1 else { return }
        for i in 0..<(stations.count - 1) {
            let stationX = centerX + CGFloat(i - displayIndex) * L.stationSpacing + dragOffset
            for j in 1...L.minorTickCount {
                let mx = stationX + L.stationSpacing * CGFloat(j) / CGFloat(L.minorTickCount + 1)
                var t = Path()
                t.move(to: CGPoint(x: mx, y: scaleY))
                t.addLine(to: CGPoint(x: mx, y: scaleY - L.minorTickH))
                ctx.stroke(t, with: .color(accentColor.opacity(0.22)), lineWidth: 0.5)
            }
        }
    }

    // MARK: Station markers

    private func stationMarkers(centerX: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(stations.indices, id: \.self) { i in
                StationMarkerView(
                    station: stations[i],
                    isSelected: i == displayIndex,
                    accentColor: accentColor
                )
                .frame(width: L.stationSpacing, height: L.height)
            }
        }
        .offset(x: markerOffset(centerX: centerX))
    }

    // MARK: Needle

    private func needle(width: CGFloat) -> some View {
        // Outer frame fills the full dial width/height; inner frame centers the
        // 1.5pt needle horizontally and pins it to the top (reaching the scale line).
        Rectangle()
            .fill(EchoTheme.needle)
            .frame(width: 1.5, height: L.scaleLineY)
            .shadow(color: EchoTheme.needle.opacity(0.9), radius: 3)
            .shadow(color: EchoTheme.needle.opacity(0.5), radius: 9)
            .frame(width: width, height: L.height, alignment: .top)
            .allowsHitTesting(false)
    }

    // MARK: Geometry

    private func markerOffset(centerX: CGFloat) -> CGFloat {
        let selectedCenter = CGFloat(displayIndex) * L.stationSpacing + L.stationSpacing / 2
        return centerX - selectedCenter + dragOffset
    }

    // MARK: Gesture

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { v in dragOffset = v.translation.width }
            .onEnded { v in
                let delta = Int((-v.translation.width / L.stationSpacing).rounded())
                let newIndex = max(0, min(stations.count - 1, displayIndex + delta))
                withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                    displayIndex = newIndex
                    dragOffset = 0
                }
                if newIndex != selectedIndex {
                    Task { await onTune(newIndex) }
                }
            }
    }
}

// MARK: - StationMarkerView

private struct StationMarkerView: View {
    let station: Station
    let isSelected: Bool
    let accentColor: Color

    private var tickHeight: CGFloat { isSelected ? DialL.selectedTickH : DialL.regularTickH }

    var body: some View {
        // Spacer fills the gap above the tick so its bottom edge lands on scaleLineY.
        // Space = height - tickHeight - labelAreaH = 100 - tickH - 40.
        VStack(spacing: 0) {
            Spacer(minLength: 0)

            tick

            labels
                .padding(.top, 5)
                .frame(height: DialL.labelAreaH, alignment: .top)
        }
    }

    private var tick: some View {
        RoundedRectangle(cornerRadius: 1)
            .fill(accentColor.opacity(isSelected ? 1 : 0.5))
            .frame(width: isSelected ? 2 : 1.5, height: tickHeight)
            .shadow(color: accentColor.opacity(isSelected ? 0.9 : 0), radius: 4)
            .shadow(color: accentColor.opacity(isSelected ? 0.5 : 0), radius: 10)
    }

    private var labels: some View {
        VStack(spacing: 2) {
            Text(station.callSign ?? station.name)
                .font(.system(size: 11, weight: isSelected ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(accentColor.opacity(isSelected ? 1 : 0.55))
                .lineLimit(1)
                .shadow(color: accentColor.opacity(isSelected ? 0.6 : 0), radius: 4)

            if let freq = station.frequency {
                Text(freq)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(accentColor.opacity(isSelected ? 0.6 : 0.3))
                    .lineLimit(1)
            }
        }
    }
}
