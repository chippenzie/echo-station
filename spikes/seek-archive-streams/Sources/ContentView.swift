import SwiftUI
import AVFoundation

// Known archive.org audio URLs to test. Replace or add items as needed.
private let testURLs: [String] = [
    "https://archive.org/download/KYA_San_Francisco_06-05-70/KYA_San_Francisco_06-05-70.mp3",
    "https://archive.org/download/WABC77_1962-78/WABC77_1962-78.mp3",
]

struct SeekResult: Identifiable {
    let id = UUID()
    let url: String
    let offsetSec: Double
    let timeToAudioSec: Double?
    let acceptsRanges: Bool?
    let error: String?
}

@MainActor
@Observable
final class SeekModel {
    var results: [SeekResult] = []
    var isTesting = false

    private var player: AVPlayer?
    private var startDate: Date?
    private var timeObserver: Any?

    func runTest(urlString: String) async {
        guard let url = URL(string: urlString) else { return }
        isTesting = true

        // 1. Check range request support.
        var rangeRequest = URLRequest(url: url)
        rangeRequest.setValue("bytes=0-0", forHTTPHeaderField: "Range")
        let acceptsRanges: Bool? = try? await {
            let (_, resp) = try await URLSession.shared.data(for: rangeRequest)
            let http = resp as? HTTPURLResponse
            return http?.statusCode == 206
        }()

        // 2. Seek to a random offset (10–30% into an assumed 60-minute file).
        let durationGuess = 3600.0
        let offsetSec = Double.random(in: durationGuess * 0.10 ... durationGuess * 0.30)
        let seekTime = CMTime(seconds: offsetSec, preferredTimescale: 1)

        let item = AVPlayerItem(url: url)
        let p = AVPlayer(playerItem: item)
        player = p
        startDate = Date()

        // Seek and measure playback latency.
        await p.seek(to: seekTime)
        p.play()

        let timeToAudio = await withCheckedContinuation { continuation in
            let start = Date()
            let obs = p.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 10), queue: .main) { [weak p] _ in
                guard let p else { return }
                if p.timeControlStatus == .playing {
                    continuation.resume(returning: Date().timeIntervalSince(start))
                }
            }
            timeObserver = obs
        }

        p.pause()
        if let obs = timeObserver { p.removeTimeObserver(obs) }

        results.append(SeekResult(
            url: urlString,
            offsetSec: offsetSec,
            timeToAudioSec: timeToAudio,
            acceptsRanges: acceptsRanges,
            error: nil
        ))
        isTesting = false
    }
}

struct ContentView: View {
    @State private var model = SeekModel()

    var body: some View {
        NavigationStack {
            List {
                Section("Test URLs") {
                    ForEach(testURLs, id: \.self) { url in
                        Button("Seek: \(url.components(separatedBy: "/").last ?? url)") {
                            Task { await model.runTest(urlString: url) }
                        }
                        .disabled(model.isTesting)
                    }
                }

                if !model.results.isEmpty {
                    Section("Results") {
                        ForEach(model.results) { r in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(r.url.components(separatedBy: "/").last ?? r.url)
                                    .font(.caption.bold())
                                Text(String(format: "Offset: %.0f s", r.offsetSec))
                                if let t = r.timeToAudioSec {
                                    Text(String(format: "Time-to-audio: %.2f s", t))
                                        .foregroundStyle(t < 3 ? .green : t < 5 ? .orange : .red)
                                }
                                if let ar = r.acceptsRanges {
                                    Text("Range requests: \(ar ? "✓" : "✗")")
                                }
                                if let e = r.error {
                                    Text("Error: \(e)").foregroundStyle(.red)
                                }
                            }
                            .font(.caption)
                        }
                    }
                }
            }
            .navigationTitle("Seek Spike")
            .overlay {
                if model.isTesting {
                    ProgressView("Testing…")
                        .padding()
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }
}
