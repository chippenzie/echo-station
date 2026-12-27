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

extension CatalogDocument {
    /// The stations with recordings from a year, by name.
    func listings(for year: Int) -> [StationListing] {
        stations.flatMap(listings).filter { $0.year == year }.sorted(by: Self.nameThenYear)
    }

    /// Every station and year we have for a city, by station name and then year.
    func listings(inCity city: String) -> [StationListing] {
        stations.filter { $0.cities.contains(city) }.flatMap(listings).sorted(by: Self.nameThenYear)
    }

    /// The cities with recordings, alphabetically.
    func cityListings() -> [CityListing] {
        let cities = stations.filter { !listings(for: $0).isEmpty }.flatMap(\.cities)
        return Dictionary(grouping: cities, by: { $0 })
            .map { CityListing(name: $0.key, stationCount: $0.value.count) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Every year we have for a station, oldest first.
    func listings(forStation id: String) -> [StationListing] {
        stations.filter { $0.id == id }.flatMap(listings).sorted(by: Self.nameThenYear)
    }

    /// The stations and years that match a search, by station name and then year. Empty for a blank search.
    func listings(matching query: String) -> [StationListing] {
        let words = query.searchWords
        guard !words.isEmpty else { return [] }
        return stations.flatMap(listings).filter { $0.matches(words) }.sorted(by: Self.nameThenYear)
    }

    /// Whether there is still something to play for a saved preset.
    func has(_ preset: StationPreset) -> Bool {
        listings(forStation: preset.stationId).contains { $0.year == preset.year }
    }

    /// The stations with recordings, by name.
    func stationSummaries() -> [StationSummary] {
        stations.compactMap { station in
            let years = listings(for: station)
            return years.first.map { StationSummary(id: station.id, name: $0.name, yearCount: years.count) }
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// One listing for each year a station has recordings from, with recordings in air-date order.
    private func listings(for station: Station) -> [StationListing] {
        let programTypes: Set<BroadcastType> = [.aircheck, .news, .specialEvent]
        let programs = broadcasts.filter { programTypes.contains($0.type) && $0.stationIds.contains(station.id) }
        let byYear = Dictionary(grouping: programs) { $0.airDate.flatMap { Int($0.prefix(4)) } }
        return byYear.compactMap { year, broadcasts in
            year.map {
                StationListing(year: $0, station: station,
                               broadcasts: broadcasts.sorted { ($0.airDate ?? "", $0.id) < ($1.airDate ?? "", $1.id) })
            }
        }
    }

    private static func nameThenYear(_ lhs: StationListing, _ rhs: StationListing) -> Bool {
        switch lhs.name.localizedStandardCompare(rhs.name) {
        case .orderedAscending: true
        case .orderedDescending: false
        case .orderedSame: lhs.year < rhs.year
        }
    }
}
