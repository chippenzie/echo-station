import Testing
import Foundation
import Catalog
import NowPlayingResolver

// MARK: - Fixture types

private struct Fixture: Decodable {
    let schedule: Schedule
    let cases: [FixtureCase]
}

private struct FixtureCase: Decodable {
    let label: String
    let iso: String
    let tz: String
    let expected: ExpectedResult
}

private struct ExpectedResult: Decodable {
    let broadcastId: String
    let startSec: Int
    let offsetSec: Int
}

// MARK: - Tests

@Suite struct NowPlayingResolverTests {
    private static let fixture: Fixture = {
        let url = Bundle.module.url(forResource: "kya-1967-fixture", withExtension: "json")!
        let data = try! Data(contentsOf: url)
        return try! JSONDecoder().decode(Fixture.self, from: data)
    }()

    @Test func goldenFixtureConformance() throws {
        let fixture = Self.fixture
        let resolver = NowPlayingResolver(
            schedule: fixture.schedule,
            catalog: CatalogDocument(version: fixture.schedule.catalogVersion, stations: [], broadcasts: [])
        )
        let isoParser = ISO8601DateFormatter()
        isoParser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        for c in fixture.cases {
            let dt = try #require(isoParser.date(from: c.iso))
            let tz = try #require(TimeZone(identifier: c.tz))
            let result = try #require(resolver.nowPlaying(at: dt, timeZone: tz))

            #expect(result.entry.broadcastId == c.expected.broadcastId)
            #expect(result.entry.startSec == c.expected.startSec)
            #expect(result.offsetSec == c.expected.offsetSec)
        }
    }

    @Test func offsetPlusStartEqualsT() throws {
        let fixture = Self.fixture
        let resolver = NowPlayingResolver(
            schedule: fixture.schedule,
            catalog: CatalogDocument(version: fixture.schedule.catalogVersion, stations: [], broadcasts: [])
        )
        let isoParser = ISO8601DateFormatter()
        isoParser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        for c in fixture.cases {
            let dt = try #require(isoParser.date(from: c.iso))
            let tz = try #require(TimeZone(identifier: c.tz))
            let result = try #require(resolver.nowPlaying(at: dt, timeZone: tz))
            #expect(result.entry.startSec + result.offsetSec == c.expected.startSec + c.expected.offsetSec)
        }
    }
}
