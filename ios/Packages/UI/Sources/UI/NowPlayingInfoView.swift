import SwiftUI
import Catalog
import NowPlayingResolver
import Playback

// MARK: - NowPlayingInfoView

/// Station info block shown below the dial, plus playback state indicator.
public struct NowPlayingInfoView: View {
    let station: Station?
    let result: NowPlayingResult?
    let playback: PlaybackController?

    public init(station: Station?, result: NowPlayingResult?, playback: PlaybackController?) {
        self.station = station
        self.result = result
        self.playback = playback
    }

    public var body: some View {
        VStack(spacing: 6) {
            stationLine
            broadcastLine
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
    }

    // MARK: Sub-views

    @ViewBuilder
    private var stationLine: some View {
        if let station {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(station.callSign ?? station.name)
                    .font(.headline)
                if let city = station.city {
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text(city)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                playbackStateIndicator
            }
        } else {
            Text("Tuning…")
                .font(.headline)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var broadcastLine: some View {
        if let broadcast = result?.broadcast {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(broadcast.displayLabel)
                    .font(.subheadline)
                    .lineLimit(1)
                if let dj = broadcast.djNames.first {
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text(dj)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        } else if result != nil {
            Text(result!.entry.kind == .program ? "Program" : "Station break")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var playbackStateIndicator: some View {
        if let playback {
            switch playback.state {
            case .loading:
                ProgressView()
                    .scaleEffect(0.7)
            case .playing:
                Image(systemName: "waveform")
                    .foregroundStyle(.green)
                    .symbolEffect(.variableColor.iterative.dimInactiveLayers, isActive: true)
            case .paused:
                Image(systemName: "pause.fill")
                    .foregroundStyle(.secondary)
            case .failed:
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }
        }
    }
}
