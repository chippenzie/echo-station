import SwiftUI
import Catalog

// MARK: - DialView

/// Horizontal tuning scale. The needle is fixed at center; the scale
/// scrolls left/right under it. Drag release snaps to the nearest station.
public struct DialView: View {
    let stations: [Station]
    /// Source of truth from parent (e.g. seek buttons). Drives .onChange sync.
    let selectedIndex: Int
    var onTune: (Int) async -> Void

    /// Drives the visual position immediately on drag end, independent of async onTune.
    @State private var displayIndex: Int = 0
    @State private var dragOffset: CGFloat = 0

    private let stationSpacing: CGFloat = 110
    private let dialHeight: CGFloat = 88

    public init(stations: [Station], selectedIndex: Int, onTune: @escaping (Int) async -> Void) {
        self.stations = stations
        self.selectedIndex = selectedIndex
        self.onTune = onTune
        self._displayIndex = State(initialValue: selectedIndex)
    }

    public var body: some View {
        GeometryReader { geo in
            ZStack {
                dialBackground
                stationMarkers(centerX: geo.size.width / 2)
                needle
            }
            .contentShape(Rectangle())
            .gesture(dragGesture)
        }
        .frame(height: dialHeight)
        .clipped()
        .onChange(of: selectedIndex) { _, new in
            // Seek buttons or year change updated the parent — sync visuals
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                displayIndex = new
                dragOffset = 0
            }
        }
    }

    // MARK: Sub-views

    private var dialBackground: some View {
        Rectangle().fill(Color(white: 0.08))
    }

    private func stationMarkers(centerX: CGFloat) -> some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(stations.indices, id: \.self) { i in
                StationMarkerView(
                    station: stations[i],
                    isSelected: i == displayIndex
                )
                .frame(width: stationSpacing)
            }
        }
        .offset(x: markerOffset(centerX: centerX))
    }

    private var needle: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                Rectangle()
                    .fill(Color(red: 0.95, green: 0.95, blue: 0.93))
                    .frame(width: 2, height: dialHeight * 0.7)
                Circle()
                    .fill(Color(red: 0.95, green: 0.95, blue: 0.93))
                    .frame(width: 6, height: 6)
            }
            .frame(width: geo.size.width, height: dialHeight, alignment: .bottom)
        }
    }

    // MARK: Geometry

    private func markerOffset(centerX: CGFloat) -> CGFloat {
        let selectedCenter = CGFloat(displayIndex) * stationSpacing + stationSpacing / 2
        return centerX - selectedCenter + dragOffset
    }

    // MARK: Gesture

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { v in
                dragOffset = v.translation.width
            }
            .onEnded { v in
                let indexDelta = Int((-v.translation.width / stationSpacing).rounded())
                let newIndex = max(0, min(stations.count - 1, displayIndex + indexDelta))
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

    var body: some View {
        VStack(spacing: 4) {
            tick
            label
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, 10)
    }

    private var tick: some View {
        RoundedRectangle(cornerRadius: 1)
            .fill(isSelected ? Color.yellow : Color(white: 0.5))
            .frame(width: isSelected ? 2 : 1, height: isSelected ? 28 : 18)
    }

    private var label: some View {
        VStack(spacing: 2) {
            Text(station.callSign ?? station.name)
                .font(.system(size: 11, weight: isSelected ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(isSelected ? Color.yellow : Color(white: 0.65))
            if let freq = station.frequency {
                Text(freq)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(Color(white: 0.45))
            }
        }
    }
}
