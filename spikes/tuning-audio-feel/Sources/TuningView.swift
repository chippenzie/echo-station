import SwiftUI
import AVFoundation

// Dial width in points; stations are placed at equally-spaced positions.
private let dialWidth: CGFloat = 2400
private let visibleWidth: CGFloat = UIScreen.main.bounds.width

// Replace with real archive.org URLs for the spike.
private struct StationEntry {
    let name: String
    let position: CGFloat    // 0.0 … 1.0 across dialWidth
    let streamURL: String
}

private let stations: [StationEntry] = [
    .init(name: "KYA",  position: 0.20, streamURL: "https://archive.org/download/KYA_San_Francisco_06-05-70/KYA_San_Francisco_06-05-70.mp3"),
    .init(name: "WABC", position: 0.45, streamURL: "https://archive.org/download/WABC77_1962-78/WABC77_1962-78.mp3"),
    .init(name: "KHJ",  position: 0.72, streamURL: "https://archive.org/download/KHJ_Boss_Radio_1965/KHJ_Boss_Radio_1965.mp3"),
]

// Maximum number of streams prefetched simultaneously. Tune this in the spike.
private let maxPrefetchedStreams = 2

@MainActor
@Observable
final class TuningModel {
    var offsetX: CGFloat = 0
    private var players: [String: AVPlayer] = [:]

    var needlePosition: CGFloat { offsetX / dialWidth }   // 0 … 1

    // Volume for a station based on needle proximity; 0 outside half-gap.
    func volume(for station: StationEntry) -> Float {
        let gap = 1.0 / CGFloat(stations.count + 1)
        let dist = abs(needlePosition - station.position)
        guard dist < gap else { return 0 }
        return Float(1.0 - dist / gap)
    }

    func didDrag(translation: CGFloat) {
        offsetX = max(0, min(dialWidth - visibleWidth, offsetX - translation))
        updateVolumes()
        prefetchNearby()
    }

    private func updateVolumes() {
        for station in stations {
            players[station.streamURL]?.volume = volume(for: station)
        }
    }

    private func prefetchNearby() {
        let sorted = stations.sorted { abs($0.position - needlePosition) < abs($1.position - needlePosition) }
        let nearby = Array(sorted.prefix(maxPrefetchedStreams))

        // Start prefetch for nearby stations.
        for station in nearby {
            if players[station.streamURL] == nil, let url = URL(string: station.streamURL) {
                let p = AVPlayer(url: url)
                p.volume = 0
                p.play()
                players[station.streamURL] = p
            }
        }

        // Pause stations too far away to keep memory/bandwidth reasonable.
        let activeURLs = Set(nearby.map(\.streamURL))
        for (url, p) in players where !activeURLs.contains(url) {
            p.pause()
            players[url] = nil
        }
    }
}

struct TuningView: View {
    @State private var model = TuningModel()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    // Frequency scale
                    Canvas { ctx, size in
                        for station in stations {
                            let x = station.position * dialWidth - model.offsetX
                            guard x > -20 && x < size.width + 20 else { continue }
                            var path = Path()
                            path.move(to: .init(x: x, y: 0))
                            path.addLine(to: .init(x: x, y: size.height))
                            ctx.stroke(path, with: .color(.white.opacity(0.3)), lineWidth: 1)

                            ctx.draw(
                                Text(station.name).font(.caption2).foregroundStyle(.white),
                                at: .init(x: x, y: size.height / 2)
                            )
                        }
                    }
                    .frame(width: geo.size.width, height: 80)

                    // Fixed needle at center
                    Rectangle()
                        .fill(Color.orange)
                        .frame(width: 2, height: 80)
                        .position(x: geo.size.width / 2, y: 40)
                }
                .gesture(
                    DragGesture(minimumDistance: 2)
                        .onChanged { value in model.didDrag(translation: value.translation.width) }
                )
            }
            .frame(height: 80)
        }
        .navigationTitle("Tuning Feel Spike")
    }
}
