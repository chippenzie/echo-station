import Foundation

// MARK: - Station

public struct Station: Codable, Sendable {
    public let id: String
    public let kind: StationKind
    public let name: String
    public let callSign: String?
    public let city: String?
    public let frequency: String?
    public let eraStart: Int
    public let eraEnd: Int
    public let timeZone: String
    public let format: String
    public let description: String?
    public let artworkURL: URL?
}

public enum StationKind: String, Codable, Sendable {
    case historical, curated
}

// MARK: - Broadcast

public struct Broadcast: Codable, Sendable {
    public let id: String
    public let archiveItemId: String
    public let partIndex: Int?
    public let stationIds: [String]
    public let type: BroadcastType
    public let title: String
    public let airDate: String?
    public let airDatePrecision: AirDatePrecision
    public let airStartLocal: String?
    public let dayPart: DayPart?
    public let timeSource: TimeSource
    public let durationSec: Int
    public let audioURL: URL
    public let sourcePage: URL
    public let djNames: [String]
    public let musicContent: MusicContent
    public let featured: Bool
    public let notes: String?
}

extension Broadcast {
    /// Human-readable air date at the precision we actually know:
    /// "September 22, 1967", "September 1967" or "1967". Nil when undated.
    public var airDateDisplay: String? {
        guard airDatePrecision != .unknown, let airDate else { return nil }
        let parts = airDate.split(separator: "-").compactMap { Int($0) }
        guard let year = parts.first else { return nil }
        let month = parts.count > 1 ? parts[1] : nil
        let day = parts.count > 2 ? parts[2] : nil

        switch airDatePrecision {
        case .exact where month != nil && day != nil:
            return Self.format(year: year, month: month, day: day)
        case .exact, .month:
            if month != nil { return Self.format(year: year, month: month, day: nil) }
            return String(year)
        case .year, .unknown:
            return String(year)
        }
    }

    /// What to show wherever a broadcast is named: the air date, or the title if undated.
    public var displayLabel: String { airDateDisplay ?? title }

    /// Name of the audio file on archive.org, with percent escapes decoded.
    public var fileName: String { audioURL.lastPathComponent }

    private static func format(year: Int, month: Int?, day: Int?) -> String {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        guard let date = utc.date(from: DateComponents(year: year, month: month, day: day ?? 1)) else {
            return String(year)
        }
        let formatter = DateFormatter()
        formatter.calendar = utc
        formatter.timeZone = utc.timeZone
        formatter.setLocalizedDateFormatFromTemplate(day != nil ? "yMMMMd" : "yMMMM")
        return formatter.string(from: date)
    }
}

public enum BroadcastType: String, Codable, Sendable {
    case aircheck, news, commercial, jingle
    case specialEvent = "special_event"
}

public enum AirDatePrecision: String, Codable, Sendable {
    case exact, month, year, unknown
}

public enum DayPart: String, Codable, Sendable {
    case morning, midday, afternoon, evening, overnight
}

public enum TimeSource: String, Codable, Sendable {
    case metadata, transcript, reviewer, unknown
}

public enum MusicContent: String, Codable, Sendable {
    case none, telescoped, full
}

// MARK: - CatalogDocument

public struct CatalogDocument: Codable, Sendable {
    public let version: Int
    public let stations: [Station]
    public let broadcasts: [Broadcast]

    public init(version: Int, stations: [Station], broadcasts: [Broadcast]) {
        self.version = version
        self.stations = stations
        self.broadcasts = broadcasts
    }
}

// MARK: - Repository

public protocol CatalogRepository: Sendable {
    func loadCatalog() async throws -> CatalogDocument
}

public final class BundledCatalogRepository: CatalogRepository, @unchecked Sendable {
    public init() {}

    public func loadCatalog() async throws -> CatalogDocument {
        guard let url = Bundle.module.url(forResource: "catalog", withExtension: "json") else {
            throw CatalogError.fileNotFound("catalog.json")
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(CatalogDocument.self, from: data)
    }
}

public enum CatalogError: Error {
    case fileNotFound(String)
}
