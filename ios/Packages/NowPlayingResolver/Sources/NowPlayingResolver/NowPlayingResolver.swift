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
    private let includeBreaks: Bool

    /// - Parameter includeBreaks: when false (default), jingle/commercial/static entries are skipped and
    ///   a listener who tunes in during a break hears the next program from its start.
    public init(schedule: Schedule, catalog: CatalogDocument, includeBreaks: Bool = false) {
        self.schedule = schedule
        self.includeBreaks = includeBreaks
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

        var index = lo
        var offsetSec = t - week[lo].startSec
        if !includeBreaks, week[lo].kind != .program {
            // Inside a break: jump to the next program (wrapping to the week's first program).
            guard let next = week[lo...].firstIndex(where: { $0.kind == .program })
                    ?? week.firstIndex(where: { $0.kind == .program }) else { return nil }
            index = next
            offsetSec = 0
        }

        let entry = week[index]
        let nextStart = index + 1
        let nextEnd = Swift.min(index + 3, week.count)
        let upNext = nextStart < nextEnd ? Array(week[nextStart..<nextEnd]) : []

        return NowPlayingResult(
            entry: entry,
            offsetSec: offsetSec,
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
    public init() {}

    public func loadSchedule(stationId: String, year: Int) throws -> Schedule {
        let name = "\(stationId)-\(year).json"
        guard let url = Bundle.module.url(forResource: name, withExtension: "deflate") else {
            throw ScheduleError.fileNotFound("\(name).deflate")
        }
        // Compressed by the pipeline's `update-catalog`; `.zlib` here means raw DEFLATE.
        let json = try NSData(contentsOf: url).decompressed(using: .zlib)
        return try JSONDecoder().decode(Schedule.self, from: json as Data)
    }
}

public enum ScheduleError: Error {
    case fileNotFound(String)
}
