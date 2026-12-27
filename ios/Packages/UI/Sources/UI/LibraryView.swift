import SwiftUI

// MARK: - LibraryView

/// The Library tab (spec §4b): what's playing now, with the station browser below it.
/// Now Playing stays on top through every step of the browser.
struct LibraryView: View {
    @Binding var step: BrowserStep
    @Binding var searchText: String

    private let vm = RadioViewModel.shared
    /// The stream being reported. Held here, so the modal stays open if the radio moves on.
    @State private var reportedStream: StationStream?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeader(title: "Library")

            List {
                if let stream = vm.nowPlayingStream {
                    Section {
                        StationRow(listing: stream.listing, onReport: { reportedStream = $0 })
                            // A new stream starts closed, so its details never swap under a tap.
                            .id(stream.id)
                            .settingsRow()
                    } header: {
                        SettingsSectionHeader(title: "Now Playing", showsDivider: false)
                    }
                }

                Section {
                    browserRows
                } header: {
                    BrowserHeader(step: $step, showsDivider: vm.nowPlayingStream != nil)
                }
            }
            .listStyle(.grouped)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.immediately)
            // Each step starts at the top, where Now Playing is.
            .id(step)
        }
        .background(EchoTheme.faceplate.ignoresSafeArea())
        .tint(EchoTheme.backlight(for: vm.selectedYear))
        // The faceplate is always dark, so the system controls on it have to be too.
        .environment(\.colorScheme, .dark)
        .sheet(item: $reportedStream) { stream in
            ReportView(stream: stream, catalogVersion: vm.catalogVersion)
        }
    }

    @ViewBuilder
    private var browserRows: some View {
        switch step {
        case .menu:
            BrowserSearchField(text: $searchText)
                .settingsRow()
                .listRowSeparator(.hidden)
            if searchText.searchWords.isEmpty {
                menuRows
            } else {
                searchResults
            }
        case .years:
            ForEach(vm.availableYears, id: \.self) { year in
                BrowserMenuRow(title: String(year),
                               titleColor: EchoTheme.backlight(for: year),
                               detail: stationCount(vm.listings(for: year).count)) { step = .year(year) }
                    .settingsRow()
            }
        case .year(let year):
            stationRows(vm.listings(for: year))
        case .cities:
            ForEach(vm.cityListings) { city in
                BrowserMenuRow(title: city.name,
                               detail: stationCount(city.stationCount)) { step = .city(city.name) }
                    .settingsRow()
            }
        case .city(let city):
            stationRows(vm.listings(inCity: city))
        case .stations:
            ForEach(vm.stationSummaries) { station in
                BrowserMenuRow(title: station.name,
                               detail: station.yearCount == 1 ? "1 year" : "\(station.yearCount) years") {
                    step = .station(id: station.id, name: station.name)
                }
                .settingsRow()
            }
        case .station(let id, _):
            stationRows(vm.listings(forStation: id))
        }
    }

    @ViewBuilder
    private var menuRows: some View {
        BrowserMenuRow(title: "By Year") { step = .years }
            .settingsRow()
        BrowserMenuRow(title: "By City") { step = .cities }
            .settingsRow()
        BrowserMenuRow(title: "By Station") { step = .stations }
            .settingsRow()
    }

    @ViewBuilder
    private var searchResults: some View {
        let results = vm.listings(matching: searchText)
        if results.isEmpty {
            Text("No matching stations")
                .foregroundStyle(EchoTheme.textSecondary)
                .settingsRow()
        } else {
            stationRows(results)
        }
    }

    private func stationRows(_ listings: [StationListing]) -> some View {
        ForEach(listings) { listing in
            StationRow(listing: listing,
                       isPlaying: vm.isPlaying(listing),
                       onListen: { Task { await vm.listen(to: listing) } },
                       onReport: { reportedStream = $0 })
                .settingsRow()
        }
    }

    private func stationCount(_ count: Int) -> String {
        count == 1 ? "1 station" : "\(count) stations"
    }
}
