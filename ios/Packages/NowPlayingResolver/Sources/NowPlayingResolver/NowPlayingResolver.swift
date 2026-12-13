import Foundation
import Catalog

// MARK: - NowPlayingResult

public struct NowPlayingResult: Sendable {
    public let entry: ScheduleEntry
    public let offsetSec: Int
    public let upNext: [ScheduleEntry]
    public let broadcast: Broadcast?
}

// MARK: - NowPlayingResolver

public struct NowPlayingResolver: Sendable {
    private let schedule: Schedule
    private let broadcasts: [String: Broadcast]

    public init(schedule: Schedule, catalog: CatalogDocument) {
        self.schedule = schedule
        self.broadcasts = Dictionary(uniqueKeysWithValues: catalog.broadcasts.map { ($0.id, $0) })
    }

    public func nowPlaying(at dt: Date = Date(), timeZone: TimeZone) -> NowPlayingResult? {
        let wi = weekIndex(dt: dt, timeZone: timeZone)
        guard wi < schedule.weeks.count else { return nil }
        let week = schedule.weeks[wi]
        guard !week.isEmpty else { return nil }

        let t = secondsSinceMonday(dt: dt, timeZone: timeZone)

        // Binary search: rightmost entry with startSec ≤ t
        var lo = 0
        var hi = week.count - 1
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if week[mid].startSec <= t {
                lo = mid
            } else {
                hi = mid - 1
            }
        }

        let entry = week[lo]
        let nextStart = lo + 1
        let nextEnd = Swift.min(lo + 3, week.count)
        let upNext = nextStart < nextEnd ? Array(week[nextStart..<nextEnd]) : []

        return NowPlayingResult(
            entry: entry,
            offsetSec: t - entry.startSec,
            upNext: upNext,
            broadcast: entry.broadcastId.flatMap { broadcasts[$0] }
        )
    }

    // ISO week number 1-53, using the station's local timezone
    private func weekIndex(dt: Date, timeZone: TimeZone) -> Int {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = timeZone
        cal.locale = Locale(identifier: "en_US_POSIX")
        let isoWeek = cal.component(.weekOfYear, from: dt)
        return (isoWeek - 1) % schedule.rotationWeeks
    }

    // Seconds elapsed since Monday 00:00:00 in the given timezone
    private func secondsSinceMonday(dt: Date, timeZone: TimeZone) -> Int {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = timeZone
        cal.locale = Locale(identifier: "en_US_POSIX")
        guard let weekInterval = cal.dateInterval(of: .weekOfYear, for: dt) else { return 0 }
        return max(0, Int(dt.timeIntervalSince(weekInterval.start)))
    }
}

// MARK: - BundledScheduleRepository

public final class BundledScheduleRepository: @unchecked Sendable {
    private let bundle: Bundle

    public init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    public func loadSchedule(stationId: String, year: Int) throws -> Schedule {
        let name = "\(stationId)-\(year)"
        guard let url = bundle.url(forResource: name, withExtension: "json") else {
            throw ScheduleError.fileNotFound("\(name).json")
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(Schedule.self, from: data)
    }
}

public enum ScheduleError: Error {
    case fileNotFound(String)
}
