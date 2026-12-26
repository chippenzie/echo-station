import SwiftUI

// MARK: - SettingsView

/// The Settings tab (spec §4b): presets, sleep timer, scan time, support links and about.
/// It has no Figma frame of its own; the styling follows the Radio screen (Figma 2003:2).
struct SettingsView: View {
    @State private var vm = RadioViewModel.shared

    private static let archiveDonationURL = URL(string: "https://archive.org/donate")!
    private static let supportEchoStationURL = URL(string: "https://buymeacoffee.com/chippenzie")!

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("SETTINGS")
                .font(EchoTheme.faceplateLabel(size: 18))
                .foregroundStyle(EchoTheme.textPrimary)
                .kerning(2.2)
                .accessibilityLabel("Settings")
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 24)
                .padding(.top, 6)
                .padding(.bottom, 8)

            Rectangle()
                .fill(EchoTheme.divider)
                .frame(height: 0.5)
                .padding(.horizontal, 24)

            List {
                presetsSection
                sleepTimerSection
                scanTimeSection
                supportSection
                AboutSection(catalogVersion: vm.catalogVersion)
            }
            .listStyle(.grouped)
            .scrollContentBackground(.hidden)
        }
        .background(EchoTheme.faceplate.ignoresSafeArea())
        .tint(EchoTheme.backlight(for: vm.selectedYear))
        // The faceplate is always dark, so the system controls on it have to be too.
        .environment(\.colorScheme, .dark)
    }

    // MARK: Presets

    private var presetsSection: some View {
        Section {
            ForEach(PresetSlot.slots(for: vm.presets)) { slot in
                PresetSlotRow(
                    slot: slot,
                    label: slot.preset.map { vm.label(for: $0) },
                    isLast: slot.index == vm.presets.count - 1,
                    onClear: { vm.clearPreset(at: slot.index) },
                    onMove: { vm.movePresets(fromOffsets: [slot.index], toOffset: $0) }
                )
                .settingsRow()
            }
            .onMove { vm.movePresets(fromOffsets: $0, toOffset: $1) }
        } header: {
            SettingsSectionHeader(title: "Presets", showsDivider: false)
        } footer: {
            Text("Hold and drag a preset to change the order. Presets are set on the Radio tab.")
                .font(.footnote)
                .foregroundStyle(EchoTheme.textSecondary)
                .listRowInsets(SettingsMetrics.rowInsets)
        }
    }

    // MARK: Sleep timer

    private var sleepTimerSection: some View {
        Section {
            Picker("Duration", selection: $vm.sleepTimerDuration) {
                ForEach(SleepTimerDuration.allCases) { option in
                    Text(option.label).tag(option)
                }
            }
            .pickerStyle(.menu)
            .settingsRow()
        } header: {
            SettingsSectionHeader(title: "Sleep timer")
        }
    }

    // MARK: Scan time

    private var scanTimeSection: some View {
        Section {
            Picker("Time on each station", selection: $vm.scanTime) {
                ForEach(ScanTime.allCases) { option in
                    Text(option.label).tag(option)
                }
            }
            .pickerStyle(.menu)
            .settingsRow()
        } header: {
            SettingsSectionHeader(title: "Scan time")
        }
    }

    // MARK: Support

    private var supportSection: some View {
        Section {
            supportLink("Support archive.org", destination: Self.archiveDonationURL)
            supportLink("Support EchoStation", destination: Self.supportEchoStationURL)
        } header: {
            SettingsSectionHeader(title: "Support")
        }
    }

    private func supportLink(_ title: String, destination: URL) -> some View {
        Link(destination: destination) {
            HStack {
                Text(title)
                    .foregroundStyle(EchoTheme.textPrimary)
                Spacer()
                Image(systemName: "arrow.up.right")
                    .foregroundStyle(EchoTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .settingsRow()
    }
}

// MARK: - PresetSlotRow

private struct PresetSlotRow: View {
    let slot: PresetSlot
    /// Station and year, or nil when the slot is empty.
    let label: String?
    let isLast: Bool
    var onClear: () -> Void
    /// Takes the offset to move to, in `onMove` terms: the row lands before that offset.
    var onMove: (Int) -> Void

    var body: some View {
        HStack(spacing: 14) {
            presetKey

            Text(label ?? "Empty")
                .foregroundStyle(label == nil ? EchoTheme.textSecondary : EchoTheme.textPrimary)

            Spacer(minLength: 0)

            if label != nil {
                // Borderless, so only the button clears the preset and not a tap anywhere on the row.
                Button(action: onClear) { clearLabel }
                    .buttonStyle(.borderless)
            }

            Image(systemName: "line.3.horizontal")
                .foregroundStyle(EchoTheme.textSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preset \(slot.number)")
        .accessibilityValue(label ?? "Empty")
        .accessibilityActions {
            if label != nil {
                Button("Clear", action: onClear)
            }
            if slot.index > 0 {
                Button("Move up") { onMove(slot.index - 1) }
            }
            if !isLast {
                Button("Move down") { onMove(slot.index + 2) }
            }
        }
    }

    /// A small copy of the slot's button on the Radio tab, lit in the preset's decade color.
    private var presetKey: some View {
        let accent = slot.preset.map { EchoTheme.backlight(for: $0.year) }
        return Text(String(slot.number))
            .font(.system(size: 13, weight: .bold, design: .monospaced))
            .foregroundStyle(accent == nil ? EchoTheme.textSecondary : EchoTheme.textPrimary)
            .padding(.bottom, 4)
            .frame(width: 40, height: 36)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(accent == nil ? EchoTheme.buttonBg : EchoTheme.presetSavedBg)
                    .strokeBorder(accent ?? EchoTheme.divider, lineWidth: 1)
            )
            .overlay(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 1)
                    .fill(accent ?? EchoTheme.presetDimLight)
                    .frame(width: 10, height: 2)
                    .padding(.bottom, 6)
            }
    }

    /// Styled like the small SCAN button on the Radio tab, with a full-height tap area.
    private var clearLabel: some View {
        Text("CLEAR")
            .font(.system(.caption2, design: .monospaced, weight: .bold))
            .foregroundStyle(EchoTheme.textPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 3)
                    .fill(EchoTheme.badgeBg)
                    .strokeBorder(EchoTheme.divider, lineWidth: 1)
            )
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}

// MARK: - Shared styling

enum SettingsMetrics {
    /// The Radio screen's 24 pt side margins.
    static let rowInsets = EdgeInsets(top: 6, leading: 24, bottom: 6, trailing: 24)
}

/// Receiver-style lettering for a section header, under the hairline that separates sections.
struct SettingsSectionHeader: View {
    let title: String
    var showsDivider = true

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if showsDivider {
                Rectangle()
                    .fill(EchoTheme.divider)
                    .frame(height: 1)
            }
            Text(title.uppercased())
                .font(EchoTheme.faceplateLabel(size: 11))
                .foregroundStyle(EchoTheme.textSecondary)
                .kerning(1.2)
                .accessibilityLabel(title)
        }
        .listRowInsets(SettingsMetrics.rowInsets)
    }
}

extension View {
    /// Palette and margins for a row in the Settings list.
    func settingsRow() -> some View {
        font(.system(.subheadline, design: .monospaced))
            .foregroundStyle(EchoTheme.textPrimary)
            .frame(minHeight: 44)
            // Keep separators inside the side margins, like the Radio screen's dividers.
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            .alignmentGuide(.listRowSeparatorTrailing) { $0[.trailing] }
            .listRowInsets(SettingsMetrics.rowInsets)
            .listRowBackground(EchoTheme.faceplate)
            .listRowSeparatorTint(EchoTheme.divider)
            .listSectionSeparator(.hidden)
    }
}
