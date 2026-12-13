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
    private let bundle: Bundle

    public init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    public func loadCatalog() async throws -> CatalogDocument {
        guard let url = bundle.url(forResource: "catalog", withExtension: "json") else {
            throw CatalogError.fileNotFound("catalog.json")
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(CatalogDocument.self, from: data)
    }
}

public enum CatalogError: Error {
    case fileNotFound(String)
}
