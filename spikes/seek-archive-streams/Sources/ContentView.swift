import SwiftUI
import AVFoundation

// Real archive.org items confirmed Dec 2026.
// File sizes at 128 kbps ≈ 16 000 B/s, so estimated durations are rough.
struct TestAudio {
    let label: String
    let url: String
    let estimatedDurationSec: Double  // used only to cap the seek offset
}

let testItems: [TestAudio] = [
    .init(
        label: "KYA SF 1967-09-22 (Part 1)",
        url: "https://archive.org/download/KYA_San_Francisco_09-22-67/KYA%20San%20Francisco%2009-22-67%20%281%29.mp3",
        estimatedDurationSec: 1611   // 25.8 MB / 16 kB/s
    ),
    .init(
        label: "KYA SF 1967-12-09 (Part 1)",
        url: "https://archive.org/download/KYA_San_Francisco_12-09-67/KYA%20San%20Francisco%2012-09-67%20%281%29.mp3",
        estimatedDurationSec: 1646
    ),
    .init(
        label: "WABC Dan Ingram 1965–66",
        url: "https://archive.org/download/dan-ingram-compilation-wabc-1965-1966-scoped/Dan%20Ingram%20Compilation%20WABC%201966%2C%201987%20Scoped.mp3",
        estimatedDurationSec: 4178   // 66.9 MB
    ),
    .init(
        label: "WABC 1978 CFTP",
        url: "https://archive.org/download/cftp-wabc-1978-12/cftp-wabc-1978-12.mp3",
        estimatedDurationSec: 1260
    ),
]

struct SeekResult: Identifiable {
    let id = UUID()
    let label: String
    let offsetSec: Double
    let acceptsRanges: Bool?
    let timeToAudioSec: Double?
    let timedOut: Bool
}

extension SeekResult {
    var summary: String {
        var lines = [
            "URL: \(label)",
            String(format: "Seek offset: %.0f s (%.1f min)", offsetSec, offsetSec / 60),
            "Range requests: \(acceptsRanges.map { $0 ? "YES (206)" : "NO (not 206)" } ?? "unknown")",
        ]
        if timedOut {
            lines.append("Time-to-audio: TIMEOUT (>15 s)")
        } else if let t = timeToAudioSec {
            lines.append(String(format: "Time-to-audio: %.2f s  %@", t, t < 3 ? "✓ fast" : t < 6 ? "⚠ acceptable" : "✗ slow"))
        }
        return lines.joined(separator: "\n")
    }
}

@MainActor
@Observable
final class SeekModel {
    var results: [SeekResult] = []
    var isTesting = false
    var currentLabel = ""

    private var player: AVPlayer?

    func runTest(item: TestAudio) async {
        guard let url = URL(string: item.url) else { return }
        isTesting = true
        currentLabel = item.label
        player?.pause()
        player = nil

        // 1. Check range-request support — a 206 means AVPlayer can seek
        //    by jumping to the right byte offset rather than streaming from zero.
        var rangeReq = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        rangeReq.setValue("bytes=0-0", forHTTPHeaderField: "Range")
        let acceptsRanges: Bool? = try? await {
            let (_, resp) = try await URLSession.shared.data(for: rangeReq)
            return (resp as? HTTPURLResponse)?.statusCode == 206
        }()

        // 2. Seek to 20% of estimated duration — well into the file, but not
        //    so far that short files have nothing to play.
        let offsetSec = item.estimatedDurationSec * 0.20
        let seekTime = CMTime(seconds: offsetSec, preferredTimescale: 1)

        let p = AVPlayer(url: url)
        player = p

        // toleranceBefore/After: zero = frame-accurate (slower);
        // change to .positiveInfinity/.positiveInfinity for a faster coarse seek.
        let start = Date()
        let _ = await p.seek(
            to: seekTime,
            toleranceBefore: .zero,
            toleranceAfter: CMTime(seconds: 2, preferredTimescale: 1)
        )
        p.play()

        // 3. Poll timeControlStatus — simple and immune to the double-resume
        //    crash that a periodic time observer + CheckedContinuation causes.
        var elapsed = 0.0
        let timeout = 15.0
        while p.timeControlStatus != .playing && elapsed < timeout {
            try? await Task.sleep(for: .milliseconds(100))
            elapsed += 0.1
        }

        let timedOut = p.timeControlStatus != .playing
        let timeToAudio = timedOut ? nil : elapsed

        p.pause()
        player = nil

        results.append(SeekResult(
            label: item.label,
            offsetSec: offsetSec,
            acceptsRanges: acceptsRanges,
            timeToAudioSec: timeToAudio,
            timedOut: timedOut
        ))
        isTesting = false
        currentLabel = ""
    }

    func copyAllResults() -> String {
        results.map(\.summary).joined(separator: "\n\n")
    }
}

struct ContentView: View {
    @State private var model = SeekModel()
    @State private var copied = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(testItems, id: \.url) { item in
                        Button(item.label) {
                            Task { await model.runTest(item: item) }
                        }
                        .disabled(model.isTesting)
                    }
                } header: {
                    Text("Tap to seek & measure")
                } footer: {
                    Text("Seeks to 20% of each file's estimated duration. Measures range-request support and time-to-first-audio.")
                        .font(.caption)
                }

                if !model.results.isEmpty {
                    Section("Results") {
                        ForEach(model.results) { r in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(r.label).font(.caption.bold())
                                Text(String(format: "Offset %.0f s (%.1f min)", r.offsetSec, r.offsetSec / 60))
                                if let ar = r.acceptsRanges {
                                    Label(ar ? "206 Partial Content ✓" : "No range support ✗",
                                          systemImage: ar ? "checkmark.circle" : "xmark.circle")
                                        .foregroundStyle(ar ? .green : .red)
                                }
                                if r.timedOut {
                                    Label("Timeout >15 s", systemImage: "exclamationmark.triangle")
                                        .foregroundStyle(.red)
                                } else if let t = r.timeToAudioSec {
                                    Label(String(format: "%.2f s to audio", t),
                                          systemImage: t < 3 ? "speaker.wave.2.fill" : t < 6 ? "speaker.wave.1.fill" : "speaker.slash.fill")
                                        .foregroundStyle(t < 3 ? .green : t < 6 ? .orange : .red)
                                }
                            }
                            .font(.caption)
                        }

                        Button {
                            UIPasteboard.general.string = model.copyAllResults()
                            copied = true
                            Task {
                                try? await Task.sleep(for: .seconds(2))
                                copied = false
                            }
                        } label: {
                            Label(copied ? "Copied!" : "Copy for spec.md", systemImage: copied ? "checkmark" : "doc.on.clipboard")
                        }
                    }
                }
            }
            .navigationTitle("Spike 1: Seek")
            .overlay {
                if model.isTesting {
                    VStack(spacing: 8) {
                        ProgressView()
                        Text(model.currentLabel).font(.caption)
                    }
                    .padding()
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }
}
