import SwiftUI
import Catalog
import NowPlayingResolver
import Playback

// MARK: - LCD palette (fixed, independent of year/accent)

private extension Color {
    static let lcdBezel     = Color(red: 10/255,  green: 13/255,  blue: 11/255)
    static let lcdBezBorder = Color(red: 66/255,  green: 72/255,  blue: 63/255)
    static let lcdLip       = Color(red: 52/255,  green: 58/255,  blue: 49/255)
    static let lcdFace      = Color(red: 177/255, green: 194/255, blue: 138/255)
    static let lcdHighlight = Color(red: 208/255, green: 217/255, blue: 181/255)
    static let lcdPrimary   = Color(red: 38/255,  green: 59/255,  blue: 41/255)
    static let lcdSecondary = Color(red: 82/255,  green: 107/255, blue: 75/255)
    static let lcdDivider   = Color(red: 115/255, green: 142/255, blue: 101/255)
}

// MARK: - LCDDisplayView

struct LCDDisplayView: View {
    let bandFilter: RadioViewModel.BandFilter
    let station: Station?
    let isPowered: Bool
    let nowPlaying: NowPlayingResult?
    let playback: PlaybackController?
    /// Minutes left on the sleep timer; nil hides the moon.
    let sleepMinutesRemaining: Int?

    var body: some View {
        // Content drives the height; layers fill behind via background chaining
        contentStack
            .padding(.horizontal, 14)
            .padding(.top, 7)
            .padding(.bottom, 14)
            // LCD face with highlight strip
            .background {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.lcdFace)
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(Color.lcdHighlight)
                            .frame(height: 2)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 3))
            }
            // Bezel lip
            .padding(6)
            .background(RoundedRectangle(cornerRadius: 5).fill(Color.lcdLip))
            // Outer bezel
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.lcdBezel)
                    .overlay {
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(Color.lcdBezBorder, lineWidth: 1)
                    }
            }
            .padding(.horizontal, 20)
    }

    // MARK: Content

    private var contentStack: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Status: band + stereo/loc
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(bandLabel)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color.lcdPrimary)
                    .kerning(1)
                Spacer()
                if let sleepMinutesRemaining {
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Image(systemName: "moon.fill")
                            .font(.system(size: 10, weight: .bold))
                        Text("\(sleepMinutesRemaining)")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                    }
                    .foregroundStyle(Color.lcdPrimary)
                    .padding(.trailing, 8)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Sleep timer, \(sleepMinutesRemaining) min left")
                }
                if station != nil {
                    Text(bandFilter == .am ? "LOC" : "STEREO  •  LOC")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.lcdSecondary)
                        .kerning(0.3)
                }
            }

            // Frequency
            HStack(alignment: .lastTextBaseline, spacing: 0) {
                if let freq = station?.frequency {
                    let parts = freq.split(separator: " ", maxSplits: 1).map(String.init)
                    if parts.count == 2 {
                        Text(parts[0])
                            .font(.system(size: 40, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color.lcdPrimary)
                            .kerning(-2)
                        Text("  \(parts[1])")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color.lcdPrimary)
                            .padding(.bottom, 6)
                    } else {
                        Text(freq)
                            .font(.system(size: 40, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color.lcdPrimary)
                            .kerning(-2)
                    }
                } else {
                    Text("---")
                        .font(.system(size: 40, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.lcdSecondary)
                        .kerning(-2)
                }
            }
            .padding(.top, 2)

            // Station name + city
            Text(station.map(stationLabel) ?? "NO SIGNAL")
                .font(.system(size: 16, weight: .bold, design: .monospaced))
                .foregroundStyle(station != nil ? Color.lcdPrimary : Color.lcdSecondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.top, 4)

            // Divider
            Rectangle()
                .fill(Color.lcdDivider)
                .frame(height: 1)
                .padding(.top, 10)

            // Now playing block — always rendered to keep LCD height stable
            Text("NOW PLAYING")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(Color.lcdSecondary)
                .kerning(0.8)
                .padding(.top, 8)

            ZStack(alignment: .bottomLeading) {
                // Holds the row at full height: it is blank with the radio off, and long labels shrink to fit.
                Text(" ")
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .accessibilityHidden(true)
                if isPowered, let broadcast = nowPlaying?.broadcast {
                    HStack(alignment: .bottom, spacing: 0) {
                        Text(streamLabel(broadcast))
                            .font(.system(size: 15, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color.lcdPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .truncationMode(.tail)
                        Spacer(minLength: 8)
                        LCDBarsView(playbackState: playback?.state)
                            .frame(width: 32, height: 14)
                    }
                }
            }
            .padding(.top, 4)
        }
    }

    // MARK: Helpers

    private var bandLabel: String {
        switch bandFilter {
        case .fm:  return "FM 1"
        case .am:  return "AM"
        case .all: return "FM·AM"
        }
    }

    private func stationLabel(_ station: Station) -> String {
        let call = station.callSign ?? station.name
        guard let city = station.city else { return call }
        return "\(call) \(city)"
    }

    private func streamLabel(_ broadcast: Broadcast) -> String {
        guard let dj = broadcast.djNames.first, !dj.isEmpty else { return broadcast.displayLabel }
        return "\(broadcast.displayLabel) — \(dj)"
    }
}

// MARK: - LCDBarsView

private struct LCDBarsView: View {
    let playbackState: PlaybackController.State?

    var body: some View {
        switch playbackState {
        case .loading:
            ProgressView()
                .scaleEffect(0.55)
                .tint(Color.lcdPrimary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .playing:
            TimelineView(.animation(minimumInterval: 0.08)) { context in
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(0..<4, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 1)
                            .fill(Color.lcdPrimary)
                            .frame(width: 5, height: barHeight(index: i,
                                   time: context.date.timeIntervalSinceReferenceDate))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }

        default:
            HStack(alignment: .bottom, spacing: 3) {
                ForEach([3.0, 6.0, 9.0, 12.0], id: \.self) { h in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.lcdPrimary.opacity(0.3))
                        .frame(width: 5, height: h)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
    }

    private func barHeight(index: Int, time: Double) -> Double {
        let phases: [Double] = [0.0, 1.3, 0.7, 2.1]
        let freqs:  [Double] = [2.3, 1.7, 3.1, 2.0]
        let phase = phases[index] + time * freqs[index]
        let raw = (sin(phase) * 0.5 + sin(phase * 1.6) * 0.3 + 0.8) / 1.6
        return max(3, raw * 14)
    }
}
