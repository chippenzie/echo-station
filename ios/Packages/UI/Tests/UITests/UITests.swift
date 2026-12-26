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
