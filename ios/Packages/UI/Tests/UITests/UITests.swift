import Catalog
import Foundation
import Testing
@testable import UI

@Suite struct SettingsOptionsTests {
    @Test func sleepTimerOptionsMatchSpec() {
        // Debug builds add a 1 min option for testing.
        #expect(SleepTimerDuration.allCases.map(\.label).filter { $0 != "1 min" } == ["15 min", "30 min", "45 min", "60 min", "90 min"])
        #expect(SleepTimerDuration.defaultValue.label == "30 min")
        #expect(SleepTimerDuration.ninetyMinutes.duration == .seconds(5400))
    }

    @Test func scanTimeOptionsMatchSpec() {
        #expect(ScanTime.allCases.map(\.label) == ["10 sec", "30 sec", "1 min", "5 min", "10 min", "30 min"])
        #expect(ScanTime.defaultValue.label == "10 sec")
        #expect(ScanTime.thirtyMinutes.duration == .seconds(1800))
    }
}

@Suite struct PresetSlotTests {
    private let kya = StationPreset(stationId: "kya", year: 1968)
    private let wabc = StationPreset(stationId: "wabc", year: 1971)

    @Test func slotsKeepOrderAndNumbering() {
        let slots = PresetSlot.slots(for: [kya, nil, wabc])
        #expect(slots.map(\.number) == [1, 2, 3])
        #expect(slots.map(\.preset) == [kya, nil, wabc])
    }

    @Test func repeatedAndEmptySlotsHaveDistinctIds() {
        let slots = PresetSlot.slots(for: [kya, nil, kya, nil, wabc, nil])
        #expect(Set(slots.map(\.id)).count == 6)
    }

    @Test func idFollowsPresetWhenItMoves() {
        let before = PresetSlot.slots(for: [kya, wabc, nil])
        let after = PresetSlot.slots(for: [wabc, nil, kya])
        #expect(before[0].id == after[2].id)
        #expect(before[1].id == after[0].id)
    }
}

@Suite struct SleepCountdownTests {
    @Test func minutesRoundUp() {
        #expect(SleepCountdown.minutes(remaining: .seconds(1800)) == 30)
        #expect(SleepCountdown.minutes(remaining: .seconds(1799)) == 30)
        #expect(SleepCountdown.minutes(remaining: .seconds(60)) == 1)
        #expect(SleepCountdown.minutes(remaining: .seconds(1)) == 1)
        #expect(SleepCountdown.minutes(remaining: .seconds(-5)) == 0)
    }

    @Test func fadesOnlyInFinalMinute() {
        #expect(SleepCountdown.gain(remaining: .seconds(600)) == 1)
        #expect(SleepCountdown.gain(remaining: .seconds(60)) == 1)
        #expect(SleepCountdown.gain(remaining: .seconds(30)) == 0.5)
        #expect(SleepCountdown.gain(remaining: .seconds(-1)) == 0)
    }
}

@MainActor
@Suite struct SleepTimerTests {
    @Test func firstTapStartsAndSecondTapStops() {
        let vm = RadioViewModel()
        #expect(!vm.isSleepTimerRunning)
        vm.toggleSleepTimer()
        #expect(vm.sleepMinutesRemaining == vm.sleepTimerDuration.rawValue)
        vm.toggleSleepTimer()
        #expect(vm.sleepMinutesRemaining == nil)
        #expect(vm.isPowered)
    }

    @Test func turnsRadioOffWhenTimeRunsOut() async throws {
        let vm = RadioViewModel()
        vm.startSleepTimer(for: .milliseconds(50))
        for _ in 0..<100 where vm.isPowered {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(!vm.isPowered)
        #expect(!vm.isSleepTimerRunning)
    }

    @Test func powerOffStopsTimerAndTimerNeedsPower() async {
        let vm = RadioViewModel()
        vm.toggleSleepTimer()
        await vm.togglePower()
        #expect(!vm.isSleepTimerRunning)
        vm.toggleSleepTimer()
        #expect(!vm.isSleepTimerRunning)
    }
}

@Suite struct StationStreamTests {
    @Test func showsCallSignAndLocationWhenKnown() async throws {
        let catalog = try await BundledCatalogRepository().loadCatalog()
        let broadcast = try #require(catalog.broadcasts.first { $0.id == "kya-1967-09-22-p1" })
        let kya = try #require(catalog.stations.first { $0.id == "kya" })
        let mix = try #require(catalog.stations.first { $0.id == "top40-mix" })

        let stream = StationStream(year: 1967, station: kya, broadcast: broadcast)
        #expect(stream.stationName == "KYA")
        #expect(stream.location == "San Francisco, CA")

        let curated = StationStream(year: 1967, station: mix, broadcast: broadcast)
        #expect(curated.stationName == "EchoStation Top 40 Mix")
        #expect(curated.location == nil)
        #expect(curated.id != stream.id)
    }

    @Test func fileNameIsDecoded() async throws {
        let catalog = try await BundledCatalogRepository().loadCatalog()
        let broadcast = try #require(catalog.broadcasts.first { $0.id == "kya-1967-09-22-p1" })
        #expect(broadcast.fileName == "KYA San Francisco 09-22-67 (1).mp3")
    }

    @MainActor
    @Test func nothingPlaysBeforeTheCatalogLoads() {
        #expect(RadioViewModel().nowPlayingStream == nil)
    }
}

@Suite struct StreamReportTests {
    private func report(comments: String) async throws -> StreamReport {
        let catalog = try await BundledCatalogRepository().loadCatalog()
        let broadcast = try #require(catalog.broadcasts.first { $0.id == "kya-1967-09-22-p1" })
        let station = try #require(catalog.stations.first { $0.id == "kya" })
        return StreamReport(stream: StationStream(year: 1967, station: station, broadcast: broadcast),
                            reason: .deadStream, comments: comments, catalogVersion: 3)
    }

    @Test func reasonsMatchSpec() {
        #expect(ReportReason.allCases.map(\.rawValue) == ["Copyright Issue", "Dead Stream", "Other"])
    }

    @Test func emailHasTheReportAndTheStream() async throws {
        let report = try await report(comments: "  Silent after 5 min\n")
        #expect(report.subject == "EchoStation report: Dead Stream (KYA 1967)")
        for text in ["Reason: Dead Stream", "Comments:\nSilent after 5 min\n", "Station: KYA",
                     "Location: San Francisco, CA", "File: KYA San Francisco 09-22-67 (1).mp3",
                     "https://archive.org/details/KYA_San_Francisco_09-22-67",
                     "Broadcast ID: kya-1967-09-22-p1", "Catalog version: 3"] {
            #expect(report.body.contains(text))
        }
        #expect(try await self.report(comments: " ").body.contains("Comments:\nNone"))
    }

    @Test func mailtoLinkKeepsSpecialCharacters() async throws {
        let report = try await report(comments: "A+B & C? 100%")
        let url = try #require(report.mailtoURL)
        let parts = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(parts.path == "chip.harlan+echostation@gmail.com")
        #expect(parts.queryItems?.count == 2)
        #expect(parts.queryItems?.last?.value?.contains("A+B & C? 100%") == true)
        #expect(!url.absoluteString.contains("+"))
    }
}

@Suite struct StationListingTests {
    @Test func stationsInAYearAreSortedByName() async throws {
        let catalog = try await BundledCatalogRepository().loadCatalog()
        #expect(catalog.listings(for: 1970).map(\.name)
            == ["CKLW", "EchoStation Top 40 Mix", "KFRC", "KHJ", "KYA", "WCBS-FM", "WLS"])
        #expect(catalog.listings(for: 1965).map(\.name) == ["KHJ"])
        #expect(catalog.listings(for: 1975).isEmpty)
    }

    @Test func citiesAreSortedAndSharedStationsAreInBoth() async throws {
        let catalog = try await BundledCatalogRepository().loadCatalog()
        #expect(catalog.cityListings() == [
            CityListing(name: "Boston, MA", stationCount: 1),
            CityListing(name: "Chicago, IL", stationCount: 1),
            CityListing(name: "Detroit, MI", stationCount: 1),
            CityListing(name: "Los Angeles, CA", stationCount: 1),
            CityListing(name: "New York, NY", stationCount: 2),
            CityListing(name: "San Francisco, CA", stationCount: 3),
            CityListing(name: "Windsor, ON", stationCount: 1),
        ])
    }

    @Test func cityListsStationsByNameThenYear() async throws {
        let catalog = try await BundledCatalogRepository().loadCatalog()
        #expect(catalog.listings(inCity: "New York, NY").map { "\($0.name) \($0.year)" } == [
            "WABC 1966", "WABC 1967", "WABC 1971", "WABC 1973", "WABC 1977", "WABC 1978",
            "WCBS-FM 1969", "WCBS-FM 1970", "WCBS-FM 1974", "WCBS-FM 1979",
        ])
        #expect(catalog.listings(inCity: "Detroit, MI").map(\.id) == catalog.listings(inCity: "Windsor, ON").map(\.id))
    }

    @Test func stationsAreSortedAndIncludeTheMix() async throws {
        let catalog = try await BundledCatalogRepository().loadCatalog()
        #expect(catalog.stationSummaries() == [
            StationSummary(id: "cklw", name: "CKLW", yearCount: 3),
            StationSummary(id: "top40-mix", name: "EchoStation Top 40 Mix", yearCount: 6),
            StationSummary(id: "kfrc", name: "KFRC", yearCount: 4),
            StationSummary(id: "khj", name: "KHJ", yearCount: 7),
            StationSummary(id: "kmpx", name: "KMPX", yearCount: 2),
            StationSummary(id: "kya", name: "KYA", yearCount: 9),
            StationSummary(id: "wabc", name: "WABC", yearCount: 6),
            StationSummary(id: "wcbs-fm", name: "WCBS-FM", yearCount: 4),
            StationSummary(id: "wls", name: "WLS", yearCount: 4),
            StationSummary(id: "wrko", name: "WRKO", yearCount: 3),
        ])
        #expect(catalog.listings(forStation: "top40-mix").map(\.year) == [1966, 1967, 1969, 1970, 1971, 1972])
    }

    @Test func searchMatchesStationCityAndYear() async throws {
        let catalog = try await BundledCatalogRepository().loadCatalog()
        func search(_ query: String) -> [String] {
            catalog.listings(matching: query).map { "\($0.name) \($0.year)" }
        }
        #expect(search("wrko") == ["WRKO 1971", "WRKO 1973", "WRKO 1978"])
        #expect(search(" Boston, MA ") == search("wrko"))
        #expect(search("detroit") == ["CKLW 1968", "CKLW 1970", "CKLW 1973"])
        #expect(search("1968") == ["CKLW 1968", "KHJ 1968", "KMPX 1968", "KYA 1968"])
        #expect(search("68") == search("1968"))
        #expect(search("new york 1970") == ["WCBS-FM 1970"])
        #expect(search("WCBS-FM 74") == ["WCBS-FM 1974"])
        #expect(search("top 40 1966") == ["EchoStation Top 40 Mix 1966"])
        #expect(search("zzz").isEmpty)
        #expect(search(" , ").isEmpty)
    }

    @Test func listingHasEveryRecordingInDateOrder() async throws {
        let catalog = try await BundledCatalogRepository().loadCatalog()
        let kya = try #require(catalog.listings(for: 1969).first { $0.name == "KYA" })
        #expect(kya.broadcasts.map(\.airDate) == ["1969-03-31", "1969-04-18", "1969-08-29", "1969-11-04"])
        #expect(Set(kya.streams.map(\.id)).count == 4)
    }

    @MainActor
    @Test func curatedChannelsUseTheAllBand() async throws {
        let stations = try await BundledCatalogRepository().loadCatalog().stations
        func band(_ id: String) throws -> RadioViewModel.BandFilter {
            RadioViewModel.band(for: try #require(stations.first { $0.id == id }))
        }
        #expect(try band("kya") == .am)
        #expect(try band("kmpx") == .fm)
        #expect(try band("top40-mix") == .all)
    }
}

@Suite struct BrowserStepTests {
    @Test func backWalksToTheMenu() {
        #expect(BrowserStep.year(1969).title == "1969")
        #expect(BrowserStep.year(1969).previous == .years)
        #expect(BrowserStep.years.previous == .menu)
        #expect(BrowserStep.city("Boston, MA").previous == .cities)
        #expect(BrowserStep.cities.previous == .menu)
        #expect(BrowserStep.station(id: "kya", name: "KYA").title == "KYA")
        #expect(BrowserStep.station(id: "kya", name: "KYA").previous == .stations)
        #expect(BrowserStep.stations.previous == .menu)
        #expect(BrowserStep.menu.previous == nil)
    }
}
