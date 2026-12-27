import Catalog
import Foundation

/// The catalog sorted for lookup: which stations have recordings in which years.
///
/// Built once when the catalog loads. Screens ask for these lists every time they redraw, so nothing here
/// goes through the whole catalog again. `CatalogPerformanceTests` measures it.
struct StationIndex {
    /// Years with recordings, oldest first.
    let years: [Int]
    /// The cities with recordings, alphabetically.
    let cities: [CityListing]
    /// The stations with recordings, by name.
    let stations: [StationSummary]

    /// Every station and year we have, by station name and then year. The lists below keep this order,
    /// except that a city's go by year first.
    private let listings: [StationListing]
    private let listingsByYear: [Int: [StationListing]]
    private let listingsByCity: [String: [StationListing]]
    private let listingsByStation: [String: [StationListing]]
    private let dialByYear: [Int: [Station]]

    init(_ catalog: CatalogDocument) {
        let programTypes: Set<BroadcastType> = [.aircheck, .news, .specialEvent]
        var recordings: [String: [Int: [Broadcast]]] = [:]
        for broadcast in catalog.broadcasts where programTypes.contains(broadcast.type) {
            guard let year = broadcast.airDate.flatMap({ Int($0.prefix(4)) }) else { continue }
            for id in broadcast.stationIds { recordings[id, default: [:]][year, default: []].append(broadcast) }
        }

        listings = catalog.stations.flatMap { station in
            (recordings[station.id] ?? [:]).map { year, broadcasts in
                StationListing(year: year, station: station,
                               broadcasts: broadcasts.sorted { ($0.airDate ?? "", $0.id) < ($1.airDate ?? "", $1.id) })
            }
        }
        .sorted(by: Self.nameThenYear)

        listingsByYear = Dictionary(grouping: listings, by: \.year)
        listingsByStation = Dictionary(grouping: listings, by: \.station.id)
        var byCity: [String: [StationListing]] = [:]
        for listing in listings {
            for city in listing.station.cities { byCity[city, default: []].append(listing) }
        }
        listingsByCity = byCity.mapValues { $0.sorted(by: Self.yearThenName) }

        years = listingsByYear.keys.sorted()
        dialByYear = listingsByYear.mapValues { $0.map(\.station).sorted(by: Self.dialOrder) }
        cities = listingsByCity
            .map { CityListing(name: $0.key, stationCount: Set($0.value.map(\.station.id)).count) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        stations = listingsByStation
            .map { StationSummary(id: $0.key, name: $0.value[0].name, yearCount: $0.value.count) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// The stations with recordings from a year, by name.
    func listings(for year: Int) -> [StationListing] {
        listingsByYear[year] ?? []
    }

    /// Every station and year we have for a city, by year and then station name.
    func listings(inCity city: String) -> [StationListing] {
        listingsByCity[city] ?? []
    }

    /// Every year we have for a station, oldest first.
    func listings(forStation id: String) -> [StationListing] {
        listingsByStation[id] ?? []
    }

    /// The stations and years that match a search, by station name and then year. Empty for a blank search.
    func listings(matching query: String) -> [StationListing] {
        let words = query.searchWords
        guard !words.isEmpty else { return [] }
        return listings.filter { $0.matches(words) }
    }

    /// The stations with recordings from a year in dial order: AM, then FM, each by frequency.
    func dial(for year: Int) -> [Station] {
        dialByYear[year] ?? []
    }

    /// Whether there is still something to play for a saved preset.
    func has(_ preset: StationPreset) -> Bool {
        listings(forStation: preset.stationId).contains { $0.year == preset.year }
    }

    /// A random station and year, other than the one given.
    func randomListing(except current: StationPreset?) -> StationListing? {
        listings.filter { $0.station.id != current?.stationId || $0.year != current?.year }.randomElement()
    }

    // MARK: Order

    private static func nameThenYear(_ lhs: StationListing, _ rhs: StationListing) -> Bool {
        switch lhs.name.localizedStandardCompare(rhs.name) {
        case .orderedAscending: true
        case .orderedDescending: false
        case .orderedSame: lhs.year < rhs.year
        }
    }

    private static func yearThenName(_ lhs: StationListing, _ rhs: StationListing) -> Bool {
        lhs.year == rhs.year ? nameThenYear(lhs, rhs) : lhs.year < rhs.year
    }

    private static func dialOrder(_ lhs: Station, _ rhs: Station) -> Bool {
        (bandOrder(lhs), frequencyNumber(lhs)) < (bandOrder(rhs), frequencyNumber(rhs))
    }

    private static func bandOrder(_ station: Station) -> Int {
        switch station.kind {
        case .historical: station.frequency?.hasSuffix("kHz") == true ? 0 : 1
        case .curated: 2
        }
    }

    private static func frequencyNumber(_ station: Station) -> Double {
        station.frequency?.split(separator: " ").first.flatMap { Double($0) } ?? 0
    }
}
