import SwiftUI
import UIKit

// MARK: - MainControlsView
// Figma node 2003:7 — VOLUME knob (left) + SEEK/TRACK buttons (right)

struct MainControlsView: View {
    let isPowered: Bool
    let canGoPrev: Bool
    let canGoNext: Bool
    let accentColor: Color
    let volume: Float          // 0.0 – 1.0
    var onPrev: () -> Void
    var onPlay: () -> Void
    var onNext: () -> Void
    var onVolumeChange: (Float) -> Void
    var onRandom: () -> Void
    var onScan: () -> Void
    let isScanning: Bool
    var onSleep: () -> Void
    let sleepLabel: String     // the duration set in Settings, e.g. "30 min"
    let isSleepTimerRunning: Bool

    // Figma button palette
    private let cDimBg  = Color(red: 48/255,  green: 52/255,  blue: 49/255)   // #303431
    private let cDimBdr = Color(red: 84/255,  green: 90/255,  blue: 82/255)   // #545a52
    private let cPlayBg = Color(red: 64/255,  green: 70/255,  blue: 61/255)   // #40463d
    private let cPlayBdr = Color(red: 123/255, green: 132/255, blue: 115/255) // #7b8473

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(EchoTheme.divider)
                .frame(height: 1)
                .padding(.horizontal, 24)

            HStack(alignment: .top, spacing: 0) {
                volumeSection
                    .padding(.leading, 25)
                Spacer()
                seekSection
                    .padding(.trailing, 24)
            }
            .padding(.top, 16)
            .padding(.bottom, 20)
        }
    }

    // MARK: Left — volume knob

    private var volumeSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("VOLUME")
                .font(EchoTheme.faceplateLabel(size: 9))
                .foregroundStyle(EchoTheme.textSecondary)
                .kerning(1)
                .padding(.leading, 8)

            VolumeKnobView(volume: volume, accentColor: accentColor, onVolumeChange: onVolumeChange)
                .frame(width: 122, height: 122)
                .padding(.top, 6)

            HStack {
                Text("−")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(EchoTheme.textSecondary)
                Spacer()
                Text("+")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(EchoTheme.textSecondary)
            }
            .frame(width: 122)
            .padding(.top, 2)
        }
    }

    // MARK: Right — seek / track

    private var seekSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("SEEK / TRACK")
                .font(EchoTheme.faceplateLabel(size: 9))
                .foregroundStyle(EchoTheme.textSecondary)
                .kerning(1)

            // ◀◀  ▶  ▶▶ buttons
            HStack(spacing: 8) {
                trackButton("◀◀", size: 12, w: 48,
                            bg: cDimBg, border: cDimBdr,
                            enabled: isPowered && canGoPrev,
                            action: onPrev)

                playButton

                trackButton("▶▶", size: 12, w: 48,
                            bg: cDimBg, border: cDimBdr,
                            enabled: isPowered && canGoNext,
                            action: onNext)
            }
            .padding(.top, 8)

            // PREV / PLAY / NEXT labels
            HStack(spacing: 8) {
                Text("PREV").frame(width: 48)
                Text("PLAY").frame(width: 64)
                Text("NEXT").frame(width: 48)
            }
            .font(.system(size: 9, design: .monospaced))
            .foregroundStyle(EchoTheme.textSecondary)
            .padding(.top, 6)

            // RANDOM + SCAN utility buttons
            HStack(spacing: 11) {
                randomButton
                scanButton
            }
            .padding(.top, 10)

            sleepButton
                .padding(.top, 7)
        }
    }

    private var scanButton: some View {
        Button(action: onScan) {
            Text("SCAN")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(EchoTheme.textPrimary)
                .frame(width: 83, height: 27)
                .background(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(isScanning ? cPlayBg : EchoTheme.badgeBg)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .strokeBorder(isScanning ? cPlayBdr : EchoTheme.divider, lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.15), value: isScanning)
    }

    // As wide as RANDOM + SCAN and the gap between them.
    private var sleepButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            onSleep()
        } label: {
            Text("SLEEP \(sleepLabel.uppercased())")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(EchoTheme.textPrimary.opacity(isPowered ? 1 : 0.3))
                .frame(width: 176, height: 27)
                .background(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(isSleepTimerRunning ? cPlayBg : EchoTheme.badgeBg)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .strokeBorder(isSleepTimerRunning ? cPlayBdr : EchoTheme.divider, lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
        .disabled(!isPowered)
        .animation(.easeInOut(duration: 0.15), value: isSleepTimerRunning)
        .accessibilityLabel("Sleep timer, \(sleepLabel)")
        .accessibilityValue(isSleepTimerRunning ? "On" : "Off")
    }

    private var randomButton: some View {
        Button(action: onRandom) {
            Text("RANDOM")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(EchoTheme.textPrimary)
                .frame(width: 82, height: 27)
                .background(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(EchoTheme.badgeBg)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .strokeBorder(EchoTheme.divider, lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
    }

    // Always looks enabled; the icon shows what a tap does.
    private var playButton: some View {
        Button(action: onPlay) {
            Group {
                if isPowered {
                    // Sized to match the height of the ▶ glyph.
                    Image(systemName: "pause.fill")
                        .font(.system(size: 11.25, weight: .bold))
                } else {
                    Text("▶")
                        .font(.system(size: 16, weight: .bold))
                }
            }
            .foregroundStyle(EchoTheme.textPrimary)
            .frame(width: 64, height: 52)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(cPlayBg)
                    .overlay(
                        RoundedRectangle(cornerRadius: 5)
                            .strokeBorder(cPlayBdr, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.15), value: isPowered)
        .accessibilityLabel(isPowered ? "Pause" : "Play")
    }

    // MARK: Button builders

    @ViewBuilder
    private func trackButton(
        _ label: String, size: CGFloat, w: CGFloat,
        bg: Color, border: Color,
        enabled: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: size, weight: .bold))
                .foregroundStyle(EchoTheme.textPrimary.opacity(enabled ? 1 : 0.3))
                .frame(width: w, height: 52)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(bg.opacity(enabled ? 1 : 0.5))
                        .overlay(
                            RoundedRectangle(cornerRadius: 5)
                                .strokeBorder(border.opacity(enabled ? 1 : 0.4), lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    @ViewBuilder
    private func utilityButton(_ label: String, w: CGFloat) -> some View {
        Button { } label: {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(EchoTheme.textPrimary)
                .frame(width: w, height: 27)
                .background(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(EchoTheme.badgeBg)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .strokeBorder(EchoTheme.divider, lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
        .disabled(true)
        .opacity(0.5)
    }
}

// MARK: - VolumeKnobView

private struct VolumeKnobView: View {
    let volume: Float          // 0.0 – 1.0
    let accentColor: Color
    var onVolumeChange: (Float) -> Void

    // Volume at the moment a drag starts, so we accumulate deltas correctly.
    @State private var dragBaseVolume: Float? = nil

    // Knob travel: -135° (vol 0) → +135° (vol 1), centred at 0° = 50%.
    private var markerDegrees: Double {
        Double(volume) * 270.0 - 135.0
    }

    var body: some View {
        ZStack {
            // Outer shell
            Circle()
                .fill(Color(white: 0.12))
                .shadow(color: .black.opacity(0.8), radius: 10, y: 5)

            // Rim
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.30), Color(white: 0.16)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .padding(5)

            // Knurled face
            Circle()
                .fill(Color(white: 0.18))
                .padding(12)

            Circle()
                .strokeBorder(Color(white: 0.22), lineWidth: 0.5)
                .padding(12)

            // Center cap
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(white: 0.20), Color(white: 0.11)],
                        center: .init(x: 0.42, y: 0.38),
                        startRadius: 0,
                        endRadius: 28
                    )
                )
                .padding(22)

            // Accent marker — rotates with volume around the knob centre.
            // The Group fills the full frame so rotationEffect pivots on the knob centre.
            Group {
                Capsule()
                    .fill(accentColor)
                    .frame(width: 5, height: 20)
                    .offset(y: -32)
            }
            .rotationEffect(.degrees(markerDegrees))
            .animation(.interactiveSpring(duration: 0.1), value: markerDegrees)
        }
        .gesture(
            DragGesture(minimumDistance: 1)
                .onChanged { value in
                    if dragBaseVolume == nil { dragBaseVolume = volume }
                    // Drag up (negative height) → clockwise → louder
                    let delta = Float(-value.translation.height) / 150.0
                    let newVol = min(1, max(0, (dragBaseVolume ?? volume) + delta))
                    onVolumeChange(newVol)
                }
                .onEnded { _ in
                    dragBaseVolume = nil
                }
        )
        .contentShape(Circle())
    }
}
