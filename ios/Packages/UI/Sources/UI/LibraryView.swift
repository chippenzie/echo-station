import SwiftUI

// MARK: - LibraryView

/// The Library tab (spec §4b): what's playing now, then the station browser (not built yet).
struct LibraryView: View {
    private let vm = RadioViewModel.shared
    /// The stream being reported. Held here, so the modal stays open if the radio moves on.
    @State private var reportedStream: StationStream?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeader(title: "Library")

            List {
                if let stream = vm.nowPlayingStream {
                    Section {
                        StationStreamRow(stream: stream, onReport: { reportedStream = stream })
                            // A new stream starts closed, so its details never swap under a tap.
                            .id(stream.id)
                            .settingsRow()
                    } header: {
                        SettingsSectionHeader(title: "Now Playing", showsDivider: false)
                    }
                }
            }
            .listStyle(.grouped)
            .scrollContentBackground(.hidden)
        }
        .background(EchoTheme.faceplate.ignoresSafeArea())
        .tint(EchoTheme.backlight(for: vm.selectedYear))
        // The faceplate is always dark, so the system controls on it have to be too.
        .environment(\.colorScheme, .dark)
        .sheet(item: $reportedStream) { stream in
            ReportView(stream: stream, catalogVersion: vm.catalogVersion)
        }
    }
}
