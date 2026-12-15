import Foundation

// MARK: - Schedule

public struct Schedule: Codable, Sendable {
    public let stationId: String
    public let year: Int
    public let catalogVersion: Int
    public let rotationWeeks: Int
    public let weeks: [[ScheduleEntry]]

    public init(stationId: String, year: Int, catalogVersion: Int,
                rotationWeeks: Int, weeks: [[ScheduleEntry]]) {
        self.stationId = stationId; self.year = year
        self.catalogVersion = catalogVersion; self.rotationWeeks = rotationWeeks
        self.weeks = weeks
    }
}

// MARK: - ScheduleEntry

public struct ScheduleEntry: Codable, Sendable {
    public let startSec: Int
    public let broadcastId: String?
    public let kind: ScheduleEntryKind
    public let durationSec: Int

    public init(startSec: Int, broadcastId: String?, kind: ScheduleEntryKind, durationSec: Int) {
        self.startSec = startSec; self.broadcastId = broadcastId
        self.kind = kind; self.durationSec = durationSec
    }
}

public enum ScheduleEntryKind: String, Codable, Sendable {
    case program
    case breakSpot = "break_spot"
    case `static`
}
