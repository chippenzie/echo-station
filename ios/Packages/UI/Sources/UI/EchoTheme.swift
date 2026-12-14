import SwiftUI

// MARK: - EchoTheme
// Palette and helpers for the 70s hi-fi receiver aesthetic.

enum EchoTheme {

    // MARK: Glass

    /// Near-black dial window glass.
    static let dialGlass = Color(red: 13/255, green: 20/255, blue: 22/255)

    // MARK: Faceplate

    /// Brushed-silver faceplate (light mode).
    static let faceplateSilver   = Color(red: 201/255, green: 201/255, blue: 196/255)
    /// Graphite faceplate (dark mode).
    static let faceplateGraphite = Color(red: 42/255,  green: 42/255,  blue: 40/255)

    // MARK: Needle

    static let needle = Color(red: 242/255, green: 242/255, blue: 238/255)

    // MARK: Decade backlights

    /// Warm amber — 1960–1969.
    static let backlight60s = Color(red: 242/255, green: 181/255, blue: 90/255)
    /// Cool blue — 1970–1979.
    static let backlight70s = Color(red: 95/255,  green: 211/255, blue: 224/255)

    // MARK: Helpers

    static func backlight(for year: Int) -> Color {
        year >= 1970 ? backlight70s : backlight60s
    }

    static func faceplate(for scheme: ColorScheme) -> Color {
        scheme == .dark ? faceplateGraphite : faceplateSilver
    }
}
