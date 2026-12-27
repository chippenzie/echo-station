import os

/// Times the app's reads of the bundled catalog and schedules, so slow ones show up on a real iPhone.
/// To see them, filter the Mac's Console app by the category "Performance", or record with Instruments' os_signpost.
enum PerformanceLog {
    private static let logger = Logger(subsystem: "EchoStation", category: "Performance")
    private static let signposter = OSSignposter(logger: logger)

    static func measure<T>(_ name: StaticString, _ work: () throws -> T) rethrows -> T {
        let interval = signposter.beginInterval(name)
        let start = ContinuousClock.now
        defer {
            signposter.endInterval(name, interval)
            let milliseconds = (ContinuousClock.now - start) / .milliseconds(1)
            logger.notice("\(name, privacy: .public): \(milliseconds, format: .fixed(precision: 1), privacy: .public) ms")
        }
        return try work()
    }
}
