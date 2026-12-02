import SwiftUI
import AVFoundation

// Real archive.org files confirmed in spike 1 (all support HTTP 206).
struct StationEntry: Identifiable {
    let id = UUID()
    let name: String
    let position: Double    // 0.0 … 1.0 across the dial
    let url: String
}

let stations: [StationEntry] = [
    .init(name: "KYA",  position: 0.20, url: "https://archive.org/download/KYA_San_Francisco_09-22-67/KYA%20San%20Francisco%2009-22-67%20%281%29.mp3"),
    .init(name: "WABC", position: 0.50, url: "https://archive.org/download/cftp-wabc-1978-12/cftp-wabc-1978-12.mp3"),
    .init(name: "KYA2", position: 0.80, url: "https://archive.org/download/KYA_San_Francisco_12-09-67/KYA%20San%20Francisco%2012-09-67%20%281%29.mp3"),
]

// How many nearby streams to keep alive simultaneously.
// Change this in the app to test 2, 3, or 4 and observe smoothness vs. memory/battery.
enum PrefetchCount: Int, CaseIterable, Identifiable {
    case two = 2, three = 3, four = 4
    var id: Int { rawValue }
    var label: String { "\(rawValue) streams" }
}

// Volume curve: linear feels flat; sqrt (power curve) better matches human hearing.
enum VolumeCurve: String, CaseIterable, Identifiable {
    case linear, sqrt
    var id: String { rawValue }
}

@MainActor
@Observable
final class TuningModel {
    var offsetX: Double = 0            // how far the scale has scrolled left
    var prefetchCount: PrefetchCount = .two
    var volumeCurve: VolumeCurve = .sqrt

    private(set) var stationVolumes: [UUID: Double] = [:]  // shown in the debug overlay
    private var players: [UUID: AVPlayer] = [:]

    private let dialWidth: Double = 2400

    func needlePosition(dialWidth: Double, viewWidth: Double) -> Double {
        // The needle is fixed at the view center; offsetX shifts the scale under it.
        (offsetX + viewWidth / 2) / dialWidth
    }

    func scroll(to newOffset: Double, viewWidth: Double) {
        offsetX = newOffset.clamped(to: 0 ... dialWidth - viewWidth)
        for station in stations {
            let vol = volume(for: station, viewWidth: viewWidth)
            stationVolumes[station.id] = vol
            players[station.id]?.volume = Float(vol)
        }
        prefetchNearby(viewWidth: viewWidth)
    }

    private func volume(for station: StationEntry, viewWidth: Double) -> Double {
        let needlePos = needlePosition(dialWidth: dialWidth, viewWidth: viewWidth)
        let gap = 1.0 / Double(stations.count + 1)   // fade radius
        let dist = abs(needlePos - station.position)
        guard dist < gap else { return 0 }
        let linear = 1.0 - dist / gap
        return volumeCurve == .linear ? linear : sqrt(linear)
    }

    private func prefetchNearby(viewWidth: Double) {
        let needlePos = needlePosition(dialWidth: dialWidth, viewWidth: viewWidth)
        let sorted = stations.sorted { abs($0.position - needlePos) < abs($1.position - needlePos) }
        let nearby = Array(sorted.prefix(prefetchCount.rawValue))
        let nearbyIDs = Set(nearby.map(\.id))

        // Start prefetch for nearby stations.
        for station in nearby {
            if players[station.id] == nil, let url = URL(string: station.url) {
                let p = AVPlayer(url: url)
                p.volume = Float(stationVolumes[station.id] ?? 0)
                p.play()
                players[station.id] = p
            }
        }

        // Release stations that are too far away.
        for (id, p) in players where !nearbyIDs.contains(id) {
            p.pause()
            players[id] = nil
        }
    }

    func stopAll() {
        players.values.forEach { $0.pause() }
        players.removeAll()
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}

struct TuningView: View {
    @State private var model = TuningModel()
    @State private var dragBaseOffset: Double = 0   // offsetX at drag start

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                controls

                GeometryReader { geo in
                    ZStack {
                        // Dial background
                        Color(white: 0.08)

                        // Station ticks and labels
                        Canvas { ctx, size in
                            let dw = 2400.0
                            for station in stations {
                                let x = station.position * dw - model.offsetX
                                guard x > -40 && x < size.width + 40 else { continue }

                                // Tick mark
                                var tick = Path()
                                tick.move(to: .init(x: x, y: 0))
                                tick.addLine(to: .init(x: x, y: size.height * 0.6))
                                ctx.stroke(tick, with: .color(.white.opacity(0.5)), lineWidth: 2)

                                // Station label
                                ctx.draw(
                                    Text(station.name)
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundStyle(.white),
                                    at: .init(x: x, y: size.height * 0.78)
                                )

                                // Volume bar (height = vol %)
                                let vol = model.stationVolumes[station.id] ?? 0
                                if vol > 0.01 {
                                    var bar = Path()
                                    let barH = size.height * 0.5 * vol
                                    bar.addRect(.init(x: x - 2, y: size.height * 0.6 - barH, width: 4, height: barH))
                                    ctx.fill(bar, with: .color(.orange.opacity(0.8)))
                                }
                            }
                        }

                        // Fixed center needle
                        Rectangle()
                            .fill(Color.orange)
                            .frame(width: 2)
                            .frame(maxHeight: .infinity)
                    }
                    .gesture(
                        DragGesture(minimumDistance: 2)
                            .onChanged { value in
                                model.scroll(to: dragBaseOffset - value.translation.width,
                                             viewWidth: geo.size.width)
                            }
                            .onEnded { _ in
                                // Persist position so the next drag starts from here.
                                dragBaseOffset = model.offsetX
                            }
                    )
                    .onAppear {
                        // Start the dial centered on the first station (KYA at 0.20).
                        let initial = stations[0].position * 2400 - geo.size.width / 2
                        dragBaseOffset = max(0, initial)
                        model.scroll(to: dragBaseOffset, viewWidth: geo.size.width)
                    }
                }
                .frame(height: 100)
                .background(Color(white: 0.08))

                debugOverlay
            }
            .navigationTitle("Spike 2: Tuning Feel")
            .onAppear {
                try? AVAudioSession.sharedInstance().setCategory(.playback)
                try? AVAudioSession.sharedInstance().setActive(true)
            }
            .onDisappear { model.stopAll() }
        }
    }

    // MARK: Controls

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Prefetch:").font(.caption.bold())
                Picker("Prefetch", selection: $model.prefetchCount) {
                    ForEach(PrefetchCount.allCases) { c in
                        Text(c.label).tag(c)
                    }
                }
                .pickerStyle(.segmented)
            }

            HStack {
                Text("Curve:").font(.caption.bold())
                Picker("Curve", selection: $model.volumeCurve) {
                    ForEach(VolumeCurve.allCases) { c in
                        Text(c.rawValue).tag(c)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
    }

    // MARK: Debug overlay

    private var debugOverlay: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("What to observe:").font(.caption.bold())
            Text("• Swipe slowly left↔right across each station tick.")
            Text("• Does audio fade in smoothly or pop/gap?")
            Text("• Try 2 → 3 → 4 prefetch streams and note if 3+ causes stutter or gets warm.")
            Text("• Try linear vs sqrt curve — sqrt should sound more natural.")
            ForEach(stations) { s in
                let vol = model.stationVolumes[s.id] ?? 0
                HStack {
                    Text(s.name).monospacedDigit()
                    ProgressView(value: vol)
                    Text(String(format: "%.0f%%", vol * 100)).monospacedDigit()
                }
            }
        }
        .font(.caption)
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
