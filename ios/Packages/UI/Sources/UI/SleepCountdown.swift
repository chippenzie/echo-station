import Foundation

// MARK: - SleepCountdown

/// What the sleep timer shows and how loud the radio is, for a given amount of time left.
enum SleepCountdown {
    /// Audio fades out over this final stretch.
    static let fadeDuration: Duration = .seconds(60)

    /// Whole minutes left, rounded up, so a 30 min timer starts at 30 and its final minute reads 1.
    static func minutes(remaining: Duration) -> Int {
        max(0, Int((remaining / .seconds(60)).rounded(.up)))
    }

    /// Loudness multiplier: 1 until the final minute, then down to 0.
    static func gain(remaining: Duration) -> Float {
        Float(min(1, max(0, remaining / fadeDuration)))
    }
}
