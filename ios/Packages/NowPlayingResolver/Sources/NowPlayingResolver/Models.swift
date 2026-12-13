import Foundation

// MARK: - Schedule

public struct Schedule: Codable, Sendable {
    public let stationId: String
    public let year: Int
    public let catalogVersion: Int
    public let rotationWeeks: Int
    public let weeks: [[ScheduleEntry]]
}

// MARK: - ScheduleEntry

public struct ScheduleEntry: Codable, Sendable {
    public let startSec: Int
    public let broadcastId: String?
    public let kind: ScheduleEntryKind
    public let durationSec: Int
}

public enum ScheduleEntryKind: String, Codable, Sendable {
    case program
    case breakSpot = "break_spot"
    case `static`
}
