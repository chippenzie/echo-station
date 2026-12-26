import Foundation

// MARK: - SleepTimerDuration

/// How long the sleep timer runs once started. The raw value is minutes, which is what gets stored.
public enum SleepTimerDuration: Int, CaseIterable, Identifiable, Sendable {
    #if DEBUG
    /// For testing the timer without a long wait. Not in release builds.
    case oneMinute = 1
    #endif
    case fifteenMinutes = 15
    case thirtyMinutes = 30
    case fortyFiveMinutes = 45
    case sixtyMinutes = 60
    case ninetyMinutes = 90

    public static let defaultValue: Self = .thirtyMinutes

    public var id: Self { self }
    public var duration: Duration { .seconds(rawValue * 60) }
    public var label: String { "\(rawValue) min" }
}

// MARK: - ScanTime

/// How long scan stays on a station before moving on. The raw value is seconds, which is what gets stored.
public enum ScanTime: Int, CaseIterable, Identifiable, Sendable {
    case tenSeconds = 10
    case thirtySeconds = 30
    case oneMinute = 60
    case fiveMinutes = 300
    case tenMinutes = 600
    case thirtyMinutes = 1800

    public static let defaultValue: Self = .tenSeconds

    public var id: Self { self }
    public var duration: Duration { .seconds(rawValue) }
    public var label: String { rawValue < 60 ? "\(rawValue) sec" : "\(rawValue / 60) min" }
}
