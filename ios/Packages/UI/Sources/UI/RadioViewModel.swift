import Foundation
import Catalog
import NowPlayingResolver
import Playback

// MARK: - RadioViewModel

@MainActor
@Observable
public final class RadioViewModel {

    public enum LoadState {
        case loading
        case ready
        case failed(Error)
    }

    public private(set) var loadState: LoadState = .loading
    public private(set) var nowPlaying: NowPlayingResult?
    public private(set) var playback: PlaybackController?
    public private(set) var isPowered: Bool = true

    public var selectedYear: Int = 1967

    // Index into stationsForCurrentYear
    public private(set) var currentStationIndex: Int = 0

    private var catalog: CatalogDocument?

    // MARK: Computed

    public var stationsForCurrentYear: [Station] {
        guard let catalog else { return [] }
        let programTypes: Set<BroadcastType> = [.aircheck, .news, .specialEvent]
        var stationYears: [String: Set<Int>] = [:]
        for b in catalog.broadcasts where programTypes.contains(b.type) {
            guard let year = b.airDate.flatMap({ Int($0.prefix(4)) }) else { continue }
            for sid in b.stationIds { stationYears[sid, default: []].insert(year) }
        }
        // AM stations first (sorted by freq), then FM, then curated
        let matched = catalog.stations.filter { stationYears[$0.id]?.contains(selectedYear) == true }
        return matched.sorted { lhs, rhs in
            bandOrder(lhs) == bandOrder(rhs)
                ? (parsedFreq(lhs) ?? 0) < (parsedFreq(rhs) ?? 0)
                : bandOrder(lhs) < bandOrder(rhs)
        }
    }

    public var availableYears: [Int] {
        guard let catalog else { return [] }
        let programTypes: Set<BroadcastType> = [.aircheck, .news, .specialEvent]
        return Array(Set(
            catalog.broadcasts
                .filter { programTypes.contains($0.type) }
                .compactMap { $0.airDate.flatMap { Int($0.prefix(4)) } }
        )).sorted()
    }

    public var currentStation: Station? {
        let stations = stationsForCurrentYear
        guard currentStationIndex < stations.count else { return nil }
        return stations[currentStationIndex]
    }

    // MARK: Load

    public func load() async {
        do {
            catalog = try await BundledCatalogRepository().loadCatalog()
            selectedYear = availableYears.first ?? 1967
            await tuneToCurrentStation()
            loadState = .ready
        } catch {
            loadState = .failed(error)
        }
    }

    // MARK: Navigation

    public func tune(to index: Int) async {
        guard index >= 0, index < stationsForCurrentYear.count else { return }
        currentStationIndex = index
        await tuneToCurrentStation()
    }

    public func nextStation() async {
        let count = stationsForCurrentYear.count
        guard count > 0 else { return }
        currentStationIndex = (currentStationIndex + 1) % count
        await tuneToCurrentStation()
    }

    public func previousStation() async {
        let count = stationsForCurrentYear.count
        guard count > 0 else { return }
        currentStationIndex = (currentStationIndex - 1 + count) % count
        await tuneToCurrentStation()
    }

    public func selectYear(_ year: Int) async {
        selectedYear = year
        currentStationIndex = 0
        await tuneToCurrentStation()
    }

    // MARK: Controls

    public func play() { playback?.play() }
    public func pause() { playback?.pause() }

    public func togglePower() async {
        if isPowered {
            playback?.pause()
            // Keep the player alive — don't nil it out
            isPowered = false
        } else {
            isPowered = true
            guard let playback,
                  let catalog,
                  let station = currentStation,
                  let tz = TimeZone(identifier: station.timeZone),
                  let schedule = try? BundledScheduleRepository().loadSchedule(
                      stationId: station.id, year: selectedYear) else {
                await tuneToCurrentStation()
                return
            }
            let resolver = NowPlayingResolver(schedule: schedule, catalog: catalog)
            guard let result = resolver.nowPlaying(at: Date(), timeZone: tz),
                  result.broadcast?.id == playback.broadcast.id else {
                // Broadcast changed while off — full retune
                await tuneToCurrentStation()
                return
            }
            // Same broadcast — seek to current live offset in the existing stream
            nowPlaying = result
            await playback.seek(to: result.offsetSec)
        }
    }

    // MARK: Private

    private func tuneToCurrentStation() async {
        guard let catalog, let station = currentStation else {
            playback = nil
            nowPlaying = nil
            return
        }

        let scheduleRepo = BundledScheduleRepository()
        guard let schedule = try? scheduleRepo.loadSchedule(stationId: station.id, year: selectedYear),
              let tz = TimeZone(identifier: station.timeZone) else {
            playback = nil
            nowPlaying = nil
            return
        }

        let resolver = NowPlayingResolver(schedule: schedule, catalog: catalog)
        guard let result = resolver.nowPlaying(at: Date(), timeZone: tz) else {
            playback = nil
            nowPlaying = nil
            return
        }
        nowPlaying = result

        guard let broadcast = result.broadcast else {
            playback = nil
            return
        }
        playback = PlaybackController(broadcast: broadcast, offsetSec: result.offsetSec)
    }

    // MARK: Sorting helpers

    private func bandOrder(_ station: Station) -> Int {
        switch station.kind {
        case .historical:
            if let f = station.frequency {
                return f.hasSuffix("AM") ? 0 : 1
            }
            return 2
        case .curated:
            return 3
        }
    }

    private func parsedFreq(_ station: Station) -> Double? {
        guard let f = station.frequency else { return nil }
        let numeric = f.replacingOccurrences(of: " AM", with: "")
                       .replacingOccurrences(of: " FM", with: "")
        return Double(numeric)
    }
}
