import Catalog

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
