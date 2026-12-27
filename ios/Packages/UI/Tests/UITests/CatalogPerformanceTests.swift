import Catalog
import Foundation
import NowPlayingResolver
import Testing
@testable import UI

/// Shows whether the bundled station lists are getting too big (spec §10).
///
/// Times the work the app does with the catalog, at today's size and at 10 and 50 times that, and prints a table.
/// Fails if anything is over its limit at 10 times today's size.
@MainActor
@Suite(.serialized) struct CatalogPerformanceTests {
    @Test func catalogWorkStaysFast() async throws {
        let bundled = try await BundledCatalogRepository().loadCatalog()
        let index = StationIndex(bundled)
        let scales = [1, 10, 50]
        var results: [String: [Double]] = [:]
        var order: [String] = []

        for scale in scales {
            let json = try bundled.json(repeated: scale)
            let catalog = try JSONDecoder().decode(CatalogDocument.self, from: json)
            let vm = RadioViewModel(catalog: catalog)

            func time(_ name: String, _ work: () throws -> Void) rethrows {
                if results[name] == nil { order.append(name) }
                results[name, default: []].append(try Self.milliseconds(work))
            }

            try time("Decode catalog") { _ = try JSONDecoder().decode(CatalogDocument.self, from: json) }
            time("Sort catalog") { _ = StationIndex(catalog) }
            time("Radio screen") {
                _ = vm.availableYears
                _ = vm.yearsForCurrentStation
                _ = vm.stationsForCurrentYear
                _ = vm.currentStation
            }
            time("By Year list") { for year in vm.availableYears { _ = vm.listings(for: year).count } }
            time("By City list") { _ = vm.cityListings }
            time("By Station list") { _ = vm.stationSummaries }
            time("Search, one key") { for row in vm.listings(matching: "19") { _ = vm.isPlaying(row) } }
        }

        // One file is read per tune, so this depends on the longest schedule, not on the number of stations.
        let slowestSchedule = try bundled.stations.flatMap { station in
            try index.listings(forStation: station.id).map { listing in
                try Self.milliseconds(runs: 1) {
                    _ = try BundledScheduleRepository().loadSchedule(stationId: station.id, year: listing.year)
                }
            }
        }.max() ?? 0

        print("Milliseconds".padding(toLength: 18, withPad: " ", startingAt: 0)
            + scales.map { String(format: "%9d", $0 * bundled.stations.count) }.joined() + "  stations")
        for name in order {
            print(name.padding(toLength: 18, withPad: " ", startingAt: 0)
                + results[name]!.map { String(format: "%9.2f", $0) }.joined())
        }
        print(String(format: "Slowest schedule  %9.2f", slowestSchedule))

        // Reads happen at launch or behind the tuning static; the rest happens while the screen is drawing,
        // so it has to fit in one frame. Tests are not optimized, so the app itself is faster than this.
        for name in order {
            let limit = ["Decode catalog", "Sort catalog"].contains(name) ? 100.0 : 16.0
            #expect(results[name]![1] < limit, "\(name) is too slow with 10 times the stations")
        }
        #expect(slowestSchedule < 100, "The longest schedule takes too long to read")
    }

    /// The fastest of several runs, which is the one least disturbed by other work on the Mac.
    private static func milliseconds(runs: Int = 3, _ work: () throws -> Void) rethrows -> Double {
        var best = Duration.seconds(1000)
        for _ in 0..<runs { best = min(best, try ContinuousClock().measure(work)) }
        return best / .milliseconds(1)
    }
}

private extension CatalogDocument {
    /// This catalog's JSON several times over, as if we had that many more stations.
    func json(repeated count: Int) throws -> Data {
        var root = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(self)) as? [String: Any])
        let stations = try #require(root["stations"] as? [[String: Any]])
        let broadcasts = try #require(root["broadcasts"] as? [[String: Any]])
        root["stations"] = (0..<count).flatMap { copy in
            stations.map { $0.merging(["id": "\($0["id"]!)-\(copy)"]) { $1 } }
        }
        root["broadcasts"] = (0..<count).flatMap { copy in
            broadcasts.map { broadcast in
                let stationIds = (broadcast["stationIds"] as? [String] ?? []).map { "\($0)-\(copy)" }
                return broadcast.merging(["id": "\(broadcast["id"]!)-\(copy)", "stationIds": stationIds]) { $1 }
            }
        }
        return try JSONSerialization.data(withJSONObject: root)
    }
}
