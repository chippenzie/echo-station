import SwiftUI

// MARK: - StationRow

/// How the Library tab shows a station, in every section: year, station and location, with a
/// dropdown for each recording's air date, file name, archive.org page and reporting.
struct StationRow: View {
    let listing: StationListing
    var isPlaying = false
    /// Nil hides the Listen button, as in Now Playing, where the station is already on.
    var onListen: (() -> Void)?
    var onReport: (StationStream) -> Void

    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                summary
                if let onListen {
                    listenButton(onListen)
                }
                chevron
            }
            if isExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(listing.streams.enumerated()), id: \.element.id) { index, stream in
                        if index > 0 {
                            Rectangle()
                                .fill(EchoTheme.divider)
                                .frame(height: 1)
                        }
                        StreamDetails(stream: stream, onReport: { onReport(stream) })
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 6)
                .transition(.opacity)
            }
        }
        // Each control only responds to taps on itself and not on the whole row.
        .buttonStyle(.borderless)
    }

    private func toggle() {
        withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() }
    }

    // MARK: Summary

    private var summary: some View {
        Button(action: toggle) {
            HStack(spacing: 14) {
                Text(String(listing.year))
                    .font(.system(.title3, design: .monospaced, weight: .bold))
                    .foregroundStyle(EchoTheme.backlight(for: listing.year))
                    .fixedSize()

                VStack(alignment: .leading, spacing: 2) {
                    Text(listing.name)
                        .font(.system(.subheadline, design: .monospaced, weight: .bold))
                        .foregroundStyle(EchoTheme.textPrimary)
                    if let location = listing.location {
                        Text(location)
                            .font(.system(.footnote, design: .monospaced))
                            .foregroundStyle(EchoTheme.textSecondary)
                    }
                }
                .multilineTextAlignment(.leading)

                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([String(listing.year), listing.name, listing.location]
            .compactMap { $0 }.joined(separator: ", "))
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint("Shows or hides stream details")
        .accessibilityAddTraits(.isButton)
    }

    private func listenButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            SmallKeyLabel(title: isPlaying ? "Playing" : "Listen", isLit: isPlaying)
                .fixedSize()
        }
        .disabled(isPlaying)
        .accessibilityLabel(isPlaying ? "\(listing.name), \(String(listing.year)) is playing" : "Listen to \(listing.name), \(String(listing.year))")
    }

    private var chevron: some View {
        Button(action: toggle) {
            Image(systemName: "chevron.down")
                .font(.footnote.bold())
                .foregroundStyle(EchoTheme.textSecondary)
                .rotationEffect(.degrees(isExpanded ? 180 : 0))
                .frame(minHeight: 44)
                .padding(.leading, 6)
                .contentShape(Rectangle())
        }
        // The summary button does the same thing.
        .accessibilityHidden(true)
    }
}

// MARK: - StreamDetails

private struct StreamDetails: View {
    let stream: StationStream
    var onReport: () -> Void

    var body: some View {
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
