import Catalog
import Foundation

// MARK: - StationStream

/// One stream as the Library tab lists it: a station in a given year, and the recording behind it.
struct StationStream: Identifiable {
    let year: Int
    let station: Station
    let broadcast: Broadcast

    var id: String { "\(station.id):\(year):\(broadcast.id)" }
    var stationName: String { station.callSign ?? station.name }
    /// Nil for curated channels, which have no city.
    var location: String? { station.city }
}

// MARK: - StationListing

/// A row in the Library tab: a station in a given year, with every recording we have for it.
struct StationListing: Identifiable {
    let year: Int
    let station: Station
    let broadcasts: [Broadcast]

    var id: String { "\(station.id):\(year)" }
    var name: String { station.callSign ?? station.name }
    /// Nil for curated channels, which have no city.
    var location: String? { station.city }
    var streams: [StationStream] {
        broadcasts.map { StationStream(year: year, station: station, broadcast: $0) }
    }
}

extension StationListing {
    /// Whether every word is the start of a word in the name or city shown, or matches the year
    /// ("1970", "197" or just "70").
    func matches(_ words: [String]) -> Bool {
        let year = String(year)
        let ownWords = name.searchWords + (location ?? "").searchWords + [year]
        return words.allSatisfy { word in
            ownWords.contains { $0.hasPrefix(word) } || (word.count == 2 && year.hasSuffix(word))
        }
    }
}

extension String {
    /// The words to search by, without case, accents or punctuation: "New York, NY" is new, york, ny.
    var searchWords: [String] {
        folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
    }
}

extension StationStream {
    /// The station as a row that holds only this stream.
    var listing: StationListing { StationListing(year: year, station: station, broadcasts: [broadcast]) }
}

/// A city in the station browser, with how many stations it has.
struct CityListing: Identifiable, Equatable {
    let name: String
    let stationCount: Int

    var id: String { name }
}

/// A station in the station browser, with how many years we have for it.
struct StationSummary: Identifiable, Equatable {
    let id: String
    let name: String
    let yearCount: Int
}

extension Station {
    /// The cities a station is listed under. CKLW served two: "Windsor, ON / Detroit, MI".
    /// Empty for curated channels.
    var cities: [String] {
        (city ?? "").components(separatedBy: " / ").filter { !$0.isEmpty }
    }
}
