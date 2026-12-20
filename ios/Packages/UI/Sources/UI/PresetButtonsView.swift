import SwiftUI
import UIKit

// MARK: - PresetButtonsView
// Figma node 2003:8 — 6 preset slots, long-press to save, tap to recall.

struct PresetButtonsView: View {
    let presets: [StationPreset?]       // exactly 6 elements
    let accentColor: Color
    var onSave: (Int) -> Bool
    var onTune: (Int) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(EchoTheme.divider)
                .frame(height: 1)
                .padding(.horizontal, 24)

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("PRESETS")
                        .font(EchoTheme.faceplateLabel(size: 9))
                        .foregroundStyle(EchoTheme.textSecondary)
                        .kerning(1.2)
                    Spacer()
                    Text("HOLD TO SAVE")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(EchoTheme.textSecondary)
                        .kerning(0.4)
                }
                .padding(.top, 14)

                HStack(spacing: 6) {
                    ForEach(0..<6, id: \.self) { i in
                        PresetButtonView(
                            number: i + 1,
                            preset: presets[i],
                            accentColor: accentColor,
                            onSave: { onSave(i) },
                            onTune: { onTune(i) }
                        )
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            .padding(.horizontal, 24)
        }
    }
}

// MARK: - PresetButtonView

private struct PresetButtonView: View {
    let number: Int
    let preset: StationPreset?
    let accentColor: Color
    var onSave: () -> Bool
    var onTune: () -> Void

    @State private var lightOn = false
    @State private var isBlinking = false
    @State private var isPressing = false
    @State private var longPressTriggered = false

    private var isSaved: Bool { preset != nil }

    // Figma: saved = #464b3e bg, accentColor border; empty = buttonBg, divider border
    private var buttonBg: Color {
        isSaved
            ? Color(red: 70/255, green: 75/255, blue: 62/255)
            : EchoTheme.buttonBg
    }
    // Use the accent color of the preset's own year, not the current year.
    private var presetAccent: Color { preset.map { EchoTheme.backlight(for: $0.year) } ?? accentColor }
    // Accent border hides while pressing; returns after lift (or after save blink restores saved state).
    private var buttonBorder: Color { (isSaved && !isPressing) ? presetAccent : EchoTheme.divider }
    private var numberColor: Color   { isSaved ? EchoTheme.textPrimary : EchoTheme.textSecondary }

    // Figma: saved/lit = accentColor; empty = #565c52
    private static let dimLight = Color(red: 86/255, green: 92/255, blue: 82/255)
    // During a blink, force the dim phase so the light visibly toggles even when already saved.
    private var lightColor: Color {
        if isBlinking { return lightOn ? presetAccent : Self.dimLight }
        return isSaved ? presetAccent : Self.dimLight
    }

    var body: some View {
        Text("\(number)")
            .font(.system(size: 13, weight: .bold, design: .monospaced))
            .foregroundStyle(numberColor)
            .frame(width: 52, height: 48)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(buttonBg)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(buttonBorder, lineWidth: 1)
                    )
            )
            // Pilot light — 10×2 px, centered, 10 pt above the button bottom (Figma: top=72 within section)
            .overlay(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 1)
                    .fill(lightColor)
                    .frame(width: 10, height: 2)
                    .padding(.bottom, 10)
            }
            .onTapGesture {
                guard !longPressTriggered else {
                    longPressTriggered = false
                    return
                }
                if isSaved {
                    UISelectionFeedbackGenerator().selectionChanged()
                    onTune()
                }
            }
            .onLongPressGesture(minimumDuration: 2, pressing: { pressing in
                isPressing = pressing
                if pressing {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.6)
                }
            }) {
                longPressTriggered = true
                if onSave() {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    Task { await blink() }
                }
            }
    }

    // Three rapid on/off blinks, then leave light driven by isSaved.
    private func blink() async {
        isBlinking = true
        for _ in 0..<3 {
            lightOn = true
            try? await Task.sleep(for: .milliseconds(150))
            lightOn = false
            try? await Task.sleep(for: .milliseconds(150))
        }
        isBlinking = false
    }
}
