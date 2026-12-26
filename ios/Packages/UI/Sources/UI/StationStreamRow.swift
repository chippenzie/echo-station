import SwiftUI

// MARK: - StationStreamRow

/// How the Library tab shows a stream, in every section: year, station and location,
/// with a dropdown for the air date, the file name, the archive.org page and reporting.
struct StationStreamRow: View {
    let stream: StationStream
    var onReport: () -> Void

    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            summary
            if isExpanded {
                details
                    .padding(.top, 8)
                    .padding(.bottom, 6)
                    .transition(.opacity)
            }
        }
    }

    // MARK: Summary

    private var summary: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() }
        } label: {
            HStack(spacing: 14) {
                Text(String(stream.year))
                    .font(.system(.title3, design: .monospaced, weight: .bold))
                    .foregroundStyle(EchoTheme.backlight(for: stream.year))

                VStack(alignment: .leading, spacing: 2) {
                    Text(stream.stationName)
                        .font(.system(.subheadline, design: .monospaced, weight: .bold))
                        .foregroundStyle(EchoTheme.textPrimary)
                    if let location = stream.location {
                        Text(location)
                            .font(.system(.footnote, design: .monospaced))
                            .foregroundStyle(EchoTheme.textSecondary)
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.down")
                    .font(.footnote.bold())
                    .foregroundStyle(EchoTheme.textSecondary)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([String(stream.year), stream.stationName, stream.location]
            .compactMap { $0 }.joined(separator: ", "))
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint("Shows or hides stream details")
        .accessibilityAddTraits(.isButton)
    }

    // MARK: Details

    private var details: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 12) {
                if let airDate = stream.broadcast.airDateDisplay {
                    detail("Original Air Date", value: airDate)
                }
                detail("File", value: stream.broadcast.fileName)
            }

            HStack(spacing: 12) {
                Link(destination: stream.broadcast.sourcePage) {
                    HStack(spacing: 6) {
                        Text("View on archive.org")
                        Image(systemName: "arrow.up.right")
                            .accessibilityHidden(true)
                    }
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(EchoTheme.textPrimary)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }

                Spacer(minLength: 0)

                Button(action: onReport) { SmallKeyLabel(title: "Report") }
                    .accessibilityLabel("Report")
            }
            // Borderless, so each control only responds to taps on itself and not on the whole row.
            .buttonStyle(.borderless)
        }
    }

    private func detail(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(EchoTheme.faceplateLabel(size: 9))
                .foregroundStyle(EchoTheme.textSecondary)
                .kerning(1.2)
                .accessibilityLabel(title)
            Text(verbatim: value)
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(EchoTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
