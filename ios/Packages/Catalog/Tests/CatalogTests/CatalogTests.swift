import Foundation
import Testing
import Catalog

@Suite struct CatalogTests {
    private func broadcast(airDate: String?, precision: String) throws -> Broadcast {
        let date = airDate.map { "\"airDate\": \"\($0)\"," } ?? ""
        let json = """
        {"id":"b","archiveItemId":"a","stationIds":["kya"],"type":"aircheck","title":"Original Title",
         \(date) "airDatePrecision":"\(precision)","timeSource":"unknown","durationSec":60,
         "audioURL":"https://example.com/a.mp3","sourcePage":"https://example.com","djNames":[],
         "musicContent":"full","featured":false}
        """
        return try JSONDecoder().decode(Broadcast.self, from: Data(json.utf8))
    }

    @Test func exactDateShowsFullDate() throws {
        let b = try broadcast(airDate: "1967-09-22", precision: "exact")
        #expect(b.airDateDisplay == "September 22, 1967")
        #expect(b.displayLabel == "September 22, 1967")
    }

    @Test func monthPrecisionShowsMonthAndYear() throws {
        #expect(try broadcast(airDate: "1968-02", precision: "month").airDateDisplay == "February 1968")
    }

    @Test func yearPrecisionShowsYearOnly() throws {
        #expect(try broadcast(airDate: "1973", precision: "year").airDateDisplay == "1973")
    }

    @Test func precisionLimitsWhatIsShown() throws {
        #expect(try broadcast(airDate: "1968-02-17", precision: "month").airDateDisplay == "February 1968")
        #expect(try broadcast(airDate: "1968-02-17", precision: "year").airDateDisplay == "1968")
    }

    @Test func undatedFallsBackToTitle() throws {
        let b = try broadcast(airDate: nil, precision: "unknown")
        #expect(b.airDateDisplay == nil)
        #expect(b.displayLabel == "Original Title")
    }
}
