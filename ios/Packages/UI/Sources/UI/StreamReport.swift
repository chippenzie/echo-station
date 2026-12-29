import Foundation

// MARK: - ReportReason

enum ReportReason: String, CaseIterable, Identifiable {
    case copyright = "Copyright Issue"
    case deadStream = "Dead Stream"
    case other = "Other"

    var id: Self { self }
}

// MARK: - StreamReport

/// A listener's report about one stream, and the email it is sent as.
struct StreamReport {
    /// The "+echostation" tag lets reports be filtered in the inbox.
    static let recipient = "chip.harlan+echostation@gmail.com"

    let stream: StationStream
    let reason: ReportReason
    let comments: String
    let catalogVersion: Int?

    var subject: String { "Echo Station report: \(reason.rawValue) (\(stream.stationName) \(stream.year))" }

    var body: String {
        let broadcast = stream.broadcast
        let trimmed = comments.trimmingCharacters(in: .whitespacesAndNewlines)
        return """
        Reason: \(reason.rawValue)

        Comments:
        \(trimmed.isEmpty ? "None" : trimmed)

        Stream
        Station: \(stream.stationName)
        Location: \(stream.location ?? "None")
        Year: \(stream.year)
        Original air date: \(broadcast.airDateDisplay ?? "Unknown")
        File: \(broadcast.fileName)
        Archive page: \(broadcast.sourcePage.absoluteString)
        Audio: \(broadcast.audioURL.absoluteString)
        Broadcast ID: \(broadcast.id)
        Catalog version: \(catalogVersion.map(String.init) ?? "Unknown")
        """
    }

    /// For mail apps other than Apple Mail.
    var mailtoURL: URL? {
        // Stricter than URLComponents, which leaves "+" alone; some mail apps read that as a space.
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        guard let recipient = Self.recipient.addingPercentEncoding(withAllowedCharacters: allowed.union(["@"])),
              let subject = subject.addingPercentEncoding(withAllowedCharacters: allowed),
              let body = body.replacingOccurrences(of: "\n", with: "\r\n")
                  .addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        return URL(string: "mailto:\(recipient)?subject=\(subject)&body=\(body)")
    }
}
