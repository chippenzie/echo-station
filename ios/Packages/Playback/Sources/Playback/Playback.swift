import AVFoundation
import Catalog
import NowPlayingResolver

// MARK: - PlaybackController

/// Streams one broadcast from archive.org and seeks to the right offset on load.
///
/// Create a new instance to change the broadcast; reuse it to play/pause.
/// `offsetSec` is seconds into the audio file (= `NowPlayingResult.offsetSec`).
@MainActor
@Observable
public final class PlaybackController {

    public enum State: Sendable {
        case loading
        case playing
        case paused
        case failed(any Error)
    }

    // MARK: Observable state

    public private(set) var state: State = .loading
    /// Seconds into the current audio file, updated every second.
    public private(set) var currentOffsetSec: Int
    public let broadcast: Broadcast

    /// Output volume (0–1). Set before the stream starts to begin silent.
    public var volume: Float = 1 {
        didSet { applyVolume() }
    }

    /// Multiplier on top of `volume` (0–1). Lets the sleep timer fade the audio without
    /// disturbing a crossfade that is driving `volume` at the same time.
    public var gain: Float = 1 {
        didSet { applyVolume() }
    }

    /// Called once on the main actor the first time state becomes .playing.
    public var onPlaying: (@MainActor () -> Void)?
    /// Called on the main actor when cancel() is called (used by waitForPlaying to unblock immediately).
    public var onCancelled: (@MainActor () -> Void)?
    /// Called on the main actor when the audio file plays to its end.
    public var onFinished: (@MainActor () -> Void)?

    public private(set) var isCancelled = false

    // MARK: Private

    @ObservationIgnored private let player: AVPlayer
    @ObservationIgnored nonisolated(unsafe) private var timeObserverToken: Any?
    @ObservationIgnored nonisolated(unsafe) private var statusObservation: NSKeyValueObservation?
    @ObservationIgnored nonisolated(unsafe) private var endObserver: NSObjectProtocol?

    // MARK: Init

    public init(broadcast: Broadcast, offsetSec: Int) {
        self.broadcast = broadcast
        self.currentOffsetSec = offsetSec

        let item = AVPlayerItem(url: broadcast.audioURL)
        player = AVPlayer(playerItem: item)

        observeStatus(item: item, startSec: offsetSec)
        observeTime()
        observeEnd(item: item)
    }

    // MARK: Controls

    public func play() {
        player.play()
        if case .paused = state { state = .playing }
    }

    public func pause() {
        player.pause()
        if case .playing = state { state = .paused }
    }

    /// Permanently stops this controller. Invalidates the KVO observer so a slow-loading stream
    /// cannot auto-play after the user has already moved to another station.
    public func cancel() {
        guard !isCancelled else { return }
        isCancelled = true
        statusObservation?.invalidate()
        statusObservation = nil
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        player.pause()
        onPlaying = nil
        onFinished = nil
        onCancelled?()
        onCancelled = nil
    }

    /// Seek to a new offset within the already-loaded stream and resume playing.
    public func seek(to offsetSec: Int) async {
        state = .loading
        currentOffsetSec = offsetSec
        let target = CMTime(seconds: Double(offsetSec), preferredTimescale: 1000)
        await player.seek(to: target,
                          toleranceBefore: .zero,
                          toleranceAfter: CMTime(seconds: 2, preferredTimescale: 1))
        player.play()
        state = .playing
    }

    // MARK: Private helpers

    private func applyVolume() {
        player.volume = volume * gain
    }

    private func observeStatus(item: AVPlayerItem, startSec: Int) {
        statusObservation = item.observe(\.status, options: [.initial, .new]) { item, _ in
            switch item.status {
            case .readyToPlay:
                Task { @MainActor [weak self] in
                    guard let self, !self.isCancelled else { return }
                    var seekSec = Double(startSec)
                    // If the offset exceeds the actual file duration (e.g. a schedule slot is
                    // longer than the recording), wrap to the start rather than seeking past
                    // the end and playing silence.
                    let duration = item.duration
                    if duration.isNumeric && seekSec >= duration.seconds {
                        seekSec = 0
                    }
                    let target = CMTime(seconds: seekSec, preferredTimescale: 1000)
                    // toleranceAfter:2s matches spike-1 results (1.5–4.0 s to audio)
                    await self.player.seek(to: target,
                                           toleranceBefore: .zero,
                                           toleranceAfter: CMTime(seconds: 2, preferredTimescale: 1))
                    self.player.play()
                    self.state = .playing
                    self.onPlaying?()
                    self.onPlaying = nil
                }
            case .failed:
                let err = item.error ?? URLError(.unknown)
                Task { @MainActor [weak self] in
                    self?.state = .failed(err)
                }
            default:
                break
            }
        }
    }

    private func observeEnd(item: AVPlayerItem) {
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.isCancelled else { return }
                self.onFinished?()
            }
        }
    }

    private func observeTime() {
        timeObserverToken = player.addPeriodicTimeObserver(
            forInterval: CMTime(value: 1, timescale: 1),
            queue: .main
        ) { [weak self] time in
            // queue: .main guarantees we're on the main actor
            MainActor.assumeIsolated {
                self?.currentOffsetSec = Int(time.seconds)
            }
        }
    }

    deinit {
        statusObservation?.invalidate()
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        player.pause()
        let token = timeObserverToken
        let p = player
        if let token {
            // removeTimeObserver must be called on the same thread as addPeriodicTimeObserver
            DispatchQueue.main.async { p.removeTimeObserver(token) }
        }
    }
}
