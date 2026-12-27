import Foundation
import MediaPlayer
import SwiftUI
import Catalog
import NowPlayingResolver
import Playback

// MARK: - StationPreset

public struct StationPreset: Equatable {
    public let stationId: String
    public let year: Int
}

// MARK: - RadioViewModel

@MainActor
@Observable
public final class RadioViewModel {

    public static let shared = RadioViewModel()

    public enum LoadState {
        case loading
        case ready
        case failed(Error)
    }

    public private(set) var loadState: LoadState = .loading
    public private(set) var nowPlaying: NowPlayingResult? {
        didSet { updateTunedStream() }
    }
    /// The station, year and recording that `nowPlaying` belongs to. Saved together, because the
    /// selected station and year change a moment before the recording does.
    private var tunedStream: StationStream?
    public private(set) var playback: PlaybackController?
    public private(set) var isPowered: Bool = true
    /// Stream volume, 0.0–1.0. Applied immediately to any active playback.
    public var volume: Float = 0.7 {
        didSet {
            playback?.volume = volume
            staticNoise.masterVolume = volume * sleepGain
        }
    }

    public enum BandFilter {
        case all, fm, am
    }

    public var selectedYear: Int = 1967
    public var bandFilter: BandFilter = .fm

    // Index into stationsForCurrentYear
    public private(set) var currentStationIndex: Int = 0

    // 6 preset slots; nil = empty.
    public private(set) var presets: [StationPreset?] = Array(repeating: nil, count: 6)

    public private(set) var isScanning = false
    /// How long scan stays on each station. Set in Settings.
    public var scanTime: ScanTime = .defaultValue {
        didSet { UserDefaults.standard.set(scanTime.rawValue, forKey: DefaultsKey.scanSeconds) }
    }
    /// How long the sleep timer runs once started. Set in Settings.
    public var sleepTimerDuration: SleepTimerDuration = .defaultValue {
        didSet { UserDefaults.standard.set(sleepTimerDuration.rawValue, forKey: DefaultsKey.sleepTimerMinutes) }
    }

    /// Whole minutes left on the sleep timer, rounded up; nil while it is not running.
    public private(set) var sleepMinutesRemaining: Int?
    public var isSleepTimerRunning: Bool { sleepMinutesRemaining != nil }

    private var catalog: CatalogDocument?
    private let staticNoise = StaticNoisePlayer()
    @ObservationIgnored private var scanTask: Task<Void, Never>?
    @ObservationIgnored private var sleepTask: Task<Void, Never>?
    /// Drops from 1 to 0 over the sleep timer's final minute.
    @ObservationIgnored private var sleepGain: Float = 1 {
        didSet {
            playback?.gain = sleepGain
            staticNoise.masterVolume = volume * sleepGain
        }
    }
    @ObservationIgnored private var loadStarted = false
    // Incremented on every tune; lets concurrent tuneCrossfade calls detect they've been superseded.
    private var tuneGeneration = 0

    // MARK: Computed

    public var stationsForCurrentYear: [Station] {
        guard let catalog else { return [] }
        let programTypes: Set<BroadcastType> = [.aircheck, .news, .specialEvent]
        var stationYears: [String: Set<Int>] = [:]
        for b in catalog.broadcasts where programTypes.contains(b.type) {
            guard let year = b.airDate.flatMap({ Int($0.prefix(4)) }) else { continue }
            for sid in b.stationIds { stationYears[sid, default: []].insert(year) }
        }
        let all = catalog.stations.filter { stationYears[$0.id]?.contains(selectedYear) == true }
        let matched: [Station]
        switch bandFilter {
        case .all: matched = all
        case .fm:  matched = all.filter { $0.frequency?.hasSuffix("MHz") == true }
        case .am:  matched = all.filter { $0.frequency?.hasSuffix("kHz") == true }
        }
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

    /// Years in which the currently tuned station has program content.
    public var yearsForCurrentStation: Set<Int> {
        guard let catalog, let id = currentStation?.id else { return [] }
        let programTypes: Set<BroadcastType> = [.aircheck, .news, .specialEvent]
        return Set(catalog.broadcasts
            .filter { programTypes.contains($0.type) && $0.stationIds.contains(id) }
            .compactMap { $0.airDate.flatMap { Int($0.prefix(4)) } })
    }

    public var currentStation: Station? {
        let stations = stationsForCurrentYear
        guard currentStationIndex < stations.count else { return nil }
        return stations[currentStationIndex]
    }

    /// The stream on air, for the Library tab. Nil while the radio is off or nothing is scheduled.
    var nowPlayingStream: StationStream? {
        isPowered ? tunedStream : nil
    }

    private func updateTunedStream() {
        guard let station = currentStation, let broadcast = nowPlaying?.broadcast else {
            tunedStream = nil
            return
        }
        tunedStream = StationStream(year: selectedYear, station: station, broadcast: broadcast)
    }

    /// The stations with recordings from a year, by name, for the Library tab.
    func listings(for year: Int) -> [StationListing] {
        catalog?.listings(for: year) ?? []
    }

    /// Every station and year we have for a city, for the Library tab.
    func listings(inCity city: String) -> [StationListing] {
        catalog?.listings(inCity: city) ?? []
    }

    var cityListings: [CityListing] { catalog?.cityListings() ?? [] }

    /// Every year we have for a station, for the Library tab.
    func listings(forStation id: String) -> [StationListing] {
        catalog?.listings(forStation: id) ?? []
    }

    /// The stations and years that match a search, for the Library tab.
    func listings(matching query: String) -> [StationListing] {
        catalog?.listings(matching: query) ?? []
    }

    var stationSummaries: [StationSummary] { catalog?.stationSummaries() ?? [] }

    func isPlaying(_ listing: StationListing) -> Bool {
        isPowered && selectedYear == listing.year && currentStation?.id == listing.station.id
    }

    public func station(for id: String) -> Station? {
        catalog?.stations.first { $0.id == id }
    }

    /// Station and year, e.g. "KYA 1968".
    public func label(for preset: StationPreset) -> String {
        let station = self.station(for: preset.stationId)
        return "\(station?.callSign ?? station?.name ?? preset.stationId) \(preset.year)"
    }

    /// Version of the installed catalog; nil until it has loaded.
    public var catalogVersion: Int? { catalog?.version }

    public func stations(for year: Int) -> [Station] {
        guard let catalog else { return [] }
        let programTypes: Set<BroadcastType> = [.aircheck, .news, .specialEvent]
        var stationYears: [String: Set<Int>] = [:]
        for b in catalog.broadcasts where programTypes.contains(b.type) {
            guard let y = b.airDate.flatMap({ Int($0.prefix(4)) }) else { continue }
            for sid in b.stationIds { stationYears[sid, default: []].insert(y) }
        }
        return catalog.stations
            .filter { stationYears[$0.id]?.contains(year) == true }
            .sorted { lhs, rhs in
                bandOrder(lhs) == bandOrder(rhs)
                    ? (parsedFreq(lhs) ?? 0) < (parsedFreq(rhs) ?? 0)
                    : bandOrder(lhs) < bandOrder(rhs)
            }
    }

    // MARK: Persistence

    private enum DefaultsKey {
        static let year = "echostation.selectedYear"
        static let stationId = "echostation.stationId"
        static let scanSeconds = "echostation.scanSeconds"
        static let sleepTimerMinutes = "echostation.sleepTimerMinutes"
        static func preset(_ i: Int) -> String { "echostation.preset.\(i)" }
    }

    private func savePosition() {
        UserDefaults.standard.set(selectedYear, forKey: DefaultsKey.year)
        if let id = currentStation?.id {
            UserDefaults.standard.set(id, forKey: DefaultsKey.stationId)
        }
    }

    private func savePresets() {
        for (i, preset) in presets.enumerated() {
            if let p = preset {
                UserDefaults.standard.set("\(p.stationId):\(p.year)", forKey: DefaultsKey.preset(i))
            } else {
                UserDefaults.standard.removeObject(forKey: DefaultsKey.preset(i))
            }
        }
    }

    private func restorePresets() {
        for i in 0..<6 {
            guard let raw = UserDefaults.standard.string(forKey: DefaultsKey.preset(i)),
                  !raw.isEmpty else { continue }
            let parts = raw.split(separator: ":", maxSplits: 1)
            guard parts.count == 2,
                  let year = Int(parts[1]) else { continue }
            let preset = StationPreset(stationId: String(parts[0]), year: year)
            // A catalog update can remove a station or year. Leave its slot empty, not dead.
            if catalog?.has(preset) == true { presets[i] = preset }
        }
    }

    private func restoreSettings() {
        // A missing value reads as 0, which is not an option, so the default stays.
        if let saved = ScanTime(rawValue: UserDefaults.standard.integer(forKey: DefaultsKey.scanSeconds)) {
            scanTime = saved
        }
        if let saved = SleepTimerDuration(rawValue: UserDefaults.standard.integer(forKey: DefaultsKey.sleepTimerMinutes)) {
            sleepTimerDuration = saved
        }
    }

    private func restorePosition() {
        let savedYear = UserDefaults.standard.integer(forKey: DefaultsKey.year)
        if savedYear != 0, availableYears.contains(savedYear) {
            selectedYear = savedYear
        } else {
            selectedYear = availableYears.first ?? 1967
        }

        let savedId = UserDefaults.standard.string(forKey: DefaultsKey.stationId)

        // Set band based on the saved station's frequency, defaulting to FM
        if let savedId, let station = catalog?.stations.first(where: { $0.id == savedId }) {
            bandFilter = Self.band(for: station)
        } else {
            // First launch (nothing saved): start on the band of the first station in this year,
            // so a fresh install never lands on an empty "NO SIGNAL" dial.
            let first = stations(for: selectedYear).first
            bandFilter = first?.frequency?.hasSuffix("kHz") == true ? .am : .fm
        }

        if let savedId, let idx = stationsForCurrentYear.firstIndex(where: { $0.id == savedId }) {
            currentStationIndex = idx
        }
    }

    // MARK: Lock screen / remote commands

    private func setupRemoteCommands() {
        let rc = MPRemoteCommandCenter.shared()

        rc.playCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            if !self.isPowered { Task { await self.togglePower() } }
            return .success
        }
        rc.pauseCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            if self.isPowered { Task { await self.togglePower() } }
            return .success
        }
        rc.togglePlayPauseCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            Task { await self.togglePower() }
            return .success
        }
        rc.nextTrackCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            Task { await self.nextStation() }
            return .success
        }
        rc.previousTrackCommand.addTarget { [weak self] _ in
            guard let self else { return .commandFailed }
            Task { await self.previousStation() }
            return .success
        }

        // Disable commands that don't apply to live radio
        rc.seekForwardCommand.isEnabled = false
        rc.seekBackwardCommand.isEnabled = false
        rc.skipForwardCommand.isEnabled = false
        rc.skipBackwardCommand.isEnabled = false
        rc.changePlaybackPositionCommand.isEnabled = false
    }

    func updateNowPlaying() {
        guard isPowered, let station = currentStation else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            MPNowPlayingInfoCenter.default().playbackState = .stopped
            return
        }

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: nowPlaying?.broadcast?.displayLabel ?? station.name,
            MPMediaItemPropertyArtist: [station.callSign, station.city]
                .compactMap { $0 }.joined(separator: " · "),
            MPMediaItemPropertyAlbumTitle: "EchoStation · \(selectedYear)",
            MPNowPlayingInfoPropertyIsLiveStream: true,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
        ]

        // Show frequency as the "composer" field — visible on some lock screen layouts
        if let freq = station.frequency {
            info[MPMediaItemPropertyComposer] = freq
        }

        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = .playing
    }

    // MARK: Load

    public func load() async {
        guard !loadStarted else { return }
        loadStarted = true
        staticNoise.masterVolume = volume
        restoreSettings()
        do {
            catalog = try await BundledCatalogRepository().loadCatalog()
            restorePosition()
            restorePresets()
            setupRemoteCommands()
            await tuneInstant()
            loadState = .ready
        } catch {
            loadState = .failed(error)
        }
    }

    // MARK: Navigation

    public func tune(to index: Int) async {
        guard index >= 0, index < stationsForCurrentYear.count else { return }
        currentStationIndex = index
        savePosition()
        await tuneCrossfade()
    }

    public func nextStation() async {
        let count = stationsForCurrentYear.count
        guard count > 0 else { return }
        currentStationIndex = (currentStationIndex + 1) % count
        savePosition()
        await tuneCrossfade()
    }

    public func previousStation() async {
        let count = stationsForCurrentYear.count
        guard count > 0 else { return }
        currentStationIndex = (currentStationIndex - 1 + count) % count
        savePosition()
        await tuneCrossfade()
    }

    @discardableResult
    public func savePreset(at index: Int) -> Bool {
        if isPowered {
            guard let station = currentStation else { return false }
            presets[index] = StationPreset(stationId: station.id, year: selectedYear)
        } else {
            // Radio off: long-press erases a saved preset (blink confirms).
            guard presets[index] != nil else { return false }
            presets[index] = nil
        }
        savePresets()
        return true
    }

    public func clearPreset(at index: Int) {
        presets[index] = nil
        savePresets()
    }

    /// Reorders the preset slots. Takes the same offsets as SwiftUI's `onMove`.
    public func movePresets(fromOffsets source: IndexSet, toOffset destination: Int) {
        presets.move(fromOffsets: source, toOffset: destination)
        savePresets()
    }

    public func tuneToPreset(at index: Int) async {
        guard isPowered,
              let preset = presets[index],
              let catalog,
              let station = catalog.stations.first(where: { $0.id == preset.stationId }),
              // The same station in another year is still a change.
              station.id != currentStation?.id || preset.year != selectedYear else { return }
        selectedYear = preset.year
        bandFilter = Self.band(for: station)
        currentStationIndex = stationsForCurrentYear.firstIndex(where: { $0.id == preset.stationId }) ?? 0
        savePosition()
        await tuneCrossfade()
    }

    /// Tunes the radio to a station from the Library tab, turning it on if it is off.
    func listen(to listing: StationListing) async {
        guard !isPlaying(listing) else { return }
        // Otherwise scan would move on to another station.
        stopScan()
        isPowered = true
        selectedYear = listing.year
        bandFilter = Self.band(for: listing.station)
        currentStationIndex = stationsForCurrentYear.firstIndex { $0.id == listing.station.id } ?? 0
        savePosition()
        await tuneCrossfade()
    }

    /// The band whose dial includes a station. Curated channels have no frequency, so only `all` does.
    static func band(for station: Station) -> BandFilter {
        guard let frequency = station.frequency else { return .all }
        return frequency.hasSuffix("kHz") ? .am : .fm
    }

    public func randomStation() async {
        guard let catalog else { return }

        // Build the full cross-year pool: same broadcast-type filter as stationsForCurrentYear.
        let programTypes: Set<BroadcastType> = [.aircheck, .news, .specialEvent]
        var stationYears: [String: Set<Int>] = [:]
        for b in catalog.broadcasts where programTypes.contains(b.type) {
            guard let year = b.airDate.flatMap({ Int($0.prefix(4)) }) else { continue }
            for sid in b.stationIds { stationYears[sid, default: []].insert(year) }
        }

        // Flatten into (year, stationId) pairs, excluding the current combo.
        let currentId = currentStation?.id ?? ""
        var candidates: [(year: Int, stationId: String)] = []
        for (stationId, years) in stationYears {
            for year in years where year != selectedYear || stationId != currentId {
                candidates.append((year: year, stationId: stationId))
            }
        }

        guard let pick = candidates.randomElement(),
              let station = catalog.stations.first(where: { $0.id == pick.stationId }) else { return }

        selectedYear = pick.year
        bandFilter = Self.band(for: station)

        currentStationIndex = stationsForCurrentYear.firstIndex(where: { $0.id == pick.stationId }) ?? 0
        savePosition()
        await tuneCrossfade()
    }

    // MARK: Scan

    public func toggleScan() async {
        if isScanning {
            stopScan()
            return
        }
        if !isPowered { isPowered = true }
        isScanning = true
        scanTask = Task { [weak self] in
            await self?.runScan()
            await MainActor.run { self?.isScanning = false }
        }
    }

    private func stopScan() {
        scanTask?.cancel()
        scanTask = nil
        isScanning = false
    }

    private func runScan() async {
        guard let catalog else { return }

        let programTypes: Set<BroadcastType> = [.aircheck, .news, .specialEvent]
        var stationYears: [String: Set<Int>] = [:]
        for b in catalog.broadcasts where programTypes.contains(b.type) {
            guard let year = b.airDate.flatMap({ Int($0.prefix(4)) }) else { continue }
            for sid in b.stationIds { stationYears[sid, default: []].insert(year) }
        }

        for year in availableYears {
            guard !Task.isCancelled else { return }

            // AM ascending, then FM ascending within each year.
            let all = catalog.stations.filter { stationYears[$0.id]?.contains(year) == true }
            let am  = all.filter { $0.frequency?.hasSuffix("kHz") == true }.sorted { numericFreq($0) < numericFreq($1) }
            let fm  = all.filter { $0.frequency?.hasSuffix("MHz") == true }.sorted { numericFreq($0) < numericFreq($1) }
            let ordered = am + fm
            guard !ordered.isEmpty else { continue }

            for station in ordered {
                guard !Task.isCancelled else { return }

                selectedYear = year
                bandFilter = station.frequency?.hasSuffix("kHz") == true ? .am : .fm
                currentStationIndex = stationsForCurrentYear.firstIndex(where: { $0.id == station.id }) ?? 0
                savePosition()
                await tuneCrossfade()

                await dwellOnStation()
            }
        }
    }

    /// Waits out the scan time, or returns early if scan is cancelled. Checks the setting as it goes,
    /// so changing it in Settings applies to the station that is playing now.
    private func dwellOnStation() async {
        let start = ContinuousClock.now
        while !Task.isCancelled {
            let remaining = scanTime.duration - (ContinuousClock.now - start)
            guard remaining > .zero else { return }
            try? await Task.sleep(for: min(remaining, .seconds(1)))
        }
    }

    /// Parses the numeric portion of a frequency string like "106.9 MHz" or "1260 kHz".
    private func numericFreq(_ station: Station) -> Double {
        guard let f = station.frequency,
              let first = f.components(separatedBy: " ").first else { return 0 }
        return Double(first) ?? 0
    }

    public func cycleBandFilter() async {
        bandFilter = bandFilter == .fm ? .am : .fm
        currentStationIndex = 0
        savePosition()
        await tuneCrossfade()
    }

    public func selectYear(_ year: Int) async {
        let previousStationId = currentStation?.id
        selectedYear = year
        // Stay on the same station when it has content in the new year; otherwise start at the bottom of the dial.
        currentStationIndex = previousStationId.flatMap { id in
            stationsForCurrentYear.firstIndex { $0.id == id }
        } ?? 0
        savePosition()
        await tuneCrossfade()
    }

    // MARK: Controls

    public func togglePower() async {
        if isPowered {
            powerOff()
        } else {
            isPowered = true
            guard let playback,
                  let catalog,
                  let station = currentStation,
                  let tz = TimeZone(identifier: station.timeZone),
                  let schedule = try? BundledScheduleRepository().loadSchedule(
                      stationId: station.id, year: selectedYear) else {
                await tuneInstant()
                return
            }
            let resolver = NowPlayingResolver(schedule: schedule, catalog: catalog)
            guard let result = resolver.nowPlaying(at: Date(), timeZone: tz),
                  result.broadcast?.id == playback.broadcast.id else {
                await tuneInstant()
                return
            }
            nowPlaying = result
            await playback.seek(to: result.offsetSec)
        }
        updateNowPlaying()
    }

    private func powerOff() {
        // Stop scan first: its next station would otherwise start playing with the radio off.
        stopScan()
        // Cancel any loading stream so it cannot start playing after power-off.
        playback?.cancel()
        playback = nil
        isPowered = false
        stopSleepTimer()
    }

    // MARK: Sleep timer

    /// Starts the timer with the duration from Settings, or stops it if it is running.
    public func toggleSleepTimer() {
        if isSleepTimerRunning {
            stopSleepTimer()
        } else if isPowered {
            startSleepTimer(for: sleepTimerDuration.duration)
        }
    }

    func startSleepTimer(for duration: Duration) {
        stopSleepTimer()
        // ContinuousClock keeps counting while the device sleeps.
        let end = ContinuousClock.now + duration
        sleepMinutesRemaining = SleepCountdown.minutes(remaining: duration)
        sleepTask = Task { [weak self] in
            while !Task.isCancelled {
                let remaining = end - ContinuousClock.now
                guard let self else { return }
                guard remaining > .zero else {
                    self.powerOff()
                    self.updateNowPlaying()
                    return
                }
                self.updateSleepCountdown(remaining: remaining)
                // Small steps during the fade so the volume drops smoothly.
                let step: Duration = remaining > SleepCountdown.fadeDuration ? .seconds(1) : .milliseconds(100)
                try? await Task.sleep(for: min(remaining, step))
            }
        }
    }

    private func updateSleepCountdown(remaining: Duration) {
        // Only write on change, so the screen isn't redrawn on every tick.
        let minutes = SleepCountdown.minutes(remaining: remaining)
        if minutes != sleepMinutesRemaining { sleepMinutesRemaining = minutes }
        let gain = SleepCountdown.gain(remaining: remaining)
        if gain != sleepGain { sleepGain = gain }
    }

    /// Stops the timer and undoes any fade in progress.
    private func stopSleepTimer() {
        sleepTask?.cancel()
        sleepTask = nil
        sleepMinutesRemaining = nil
        sleepGain = 1
    }

    // MARK: Tuning — instant (initial load, no crossfade)

    private func tuneInstant() async {
        playback?.pause()
        playback = nil
        nowPlaying = nil

        guard let catalog, let station = currentStation,
              let tz = TimeZone(identifier: station.timeZone),
              let schedule = try? BundledScheduleRepository().loadSchedule(
                  stationId: station.id, year: selectedYear) else { return }

        let resolver = NowPlayingResolver(schedule: schedule, catalog: catalog)
        guard let result = resolver.nowPlaying(at: Date(), timeZone: tz) else { return }
        nowPlaying = result

        guard let broadcast = result.broadcast else { return }
        let ctrl = PlaybackController(broadcast: broadcast, offsetSec: result.offsetSec)
        ctrl.volume = volume
        ctrl.gain = sleepGain
        ctrl.onFinished = { [weak self] in Task { await self?.nextStation() } }
        playback = ctrl
        updateNowPlaying()
    }

    // MARK: Tuning — crossfade (seek buttons, dial, year change)

    private func tuneCrossfade() async {
        guard isPowered else {
            await tuneInstant()
            return
        }

        tuneGeneration += 1
        let gen = tuneGeneration

        let oldPlayback = playback
        let oldVolume = oldPlayback?.volume ?? 1

        // Phase 1 (~0.25 s): current station fades to silence, static fades in.
        async let fadeOld: Void = linearFade(from: oldVolume, to: 0, over: 0.25) { v in
            oldPlayback?.volume = v
        }
        async let fadeStatic: Void = linearFade(from: 0, to: 1, over: 0.2) { [weak self] v in
            self?.staticNoise.volume = v
        }
        _ = await (fadeOld, fadeStatic)

        // Cancel the old stream — prevents a slow-loading controller from auto-playing later.
        oldPlayback?.cancel()

        guard tuneGeneration == gen else {
            // A newer tune overtook us; leave the static for the winner to clean up.
            return
        }

        playback = nil

        // Powered off during the fade: don't start the new stream.
        guard isPowered else {
            staticNoise.volume = 0
            return
        }

        // Resolve the new station
        guard let catalog, let station = currentStation,
              let tz = TimeZone(identifier: station.timeZone),
              let schedule = try? BundledScheduleRepository().loadSchedule(
                  stationId: station.id, year: selectedYear) else {
            await linearFade(from: 1, to: 0, over: 0.3) { [weak self] v in
                self?.staticNoise.volume = v
            }
            nowPlaying = nil
            return
        }

        let resolver = NowPlayingResolver(schedule: schedule, catalog: catalog)
        guard let result = resolver.nowPlaying(at: Date(), timeZone: tz) else {
            await linearFade(from: 1, to: 0, over: 0.3) { [weak self] v in self?.staticNoise.volume = v }
            nowPlaying = nil
            return
        }

        nowPlaying = result

        guard let broadcast = result.broadcast else {
            await linearFade(from: 1, to: 0, over: 0.3) { [weak self] v in self?.staticNoise.volume = v }
            return
        }

        // Phase 2: start new stream silently; static holds while it loads (typically 1.5–4 s).
        let newPlayback = PlaybackController(broadcast: broadcast, offsetSec: result.offsetSec)
        newPlayback.volume = 0
        newPlayback.gain = sleepGain
        newPlayback.onFinished = { [weak self] in Task { await self?.nextStation() } }
        playback = newPlayback

        await waitForPlaying(newPlayback, timeout: 10)

        guard tuneGeneration == gen else {
            newPlayback.cancel()
            return
        }

        // Phase 3 (~0.3 s): new station fades in to current volume, static fades out.
        let targetVolume = volume
        async let fadeIn: Void = linearFade(from: 0, to: targetVolume, over: 0.3) { [weak newPlayback] v in
            newPlayback?.volume = v
        }
        async let fadeOutStatic: Void = linearFade(from: 1, to: 0, over: 0.3) { [weak self] v in
            self?.staticNoise.volume = v
        }
        _ = await (fadeIn, fadeOutStatic)
        updateNowPlaying()
    }

    // MARK: Helpers

    /// Waits until controller reaches .playing, is cancelled, or timeout elapses.
    private func waitForPlaying(_ controller: PlaybackController, timeout: Double) async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            let box = ResumeOnce(cont)
            controller.onPlaying = { box.resume() }
            controller.onCancelled = { box.resume() }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(timeout))
                box.resume()
            }
        }
    }

    private func linearFade(from start: Float, to end: Float, over duration: Double,
                             step: @MainActor (Float) -> Void) async {
        let n = 15
        let dt = UInt64(duration / Double(n) * 1_000_000_000)
        for i in 1...n {
            step(start + (end - start) * Float(i) / Float(n))
            if i < n { try? await Task.sleep(nanoseconds: dt) }
        }
    }

    // MARK: Sorting helpers

    private func bandOrder(_ station: Station) -> Int {
        switch station.kind {
        case .historical: return station.frequency?.hasSuffix("kHz") == true ? 0 : 1
        case .curated:    return 2
        }
    }

    private func parsedFreq(_ station: Station) -> Double? {
        guard let first = station.frequency?.components(separatedBy: " ").first else { return nil }
        return Double(first)
    }
}

// MARK: - ResumeOnce

/// Thread-safe one-shot continuation wrapper for waitForPlaying.
private final class ResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var cont: CheckedContinuation<Void, Never>?

    init(_ cont: CheckedContinuation<Void, Never>) {
        self.cont = cont
    }

    func resume() {
        lock.withLock {
            cont?.resume()
            cont = nil
        }
    }
}
