import SwiftUI

// MARK: - EchoTheme
// Palette and helpers for the 70s hi-fi receiver aesthetic.

enum EchoTheme {

    // MARK: App background (Figma dark direction)

    /// Near-black background #131514 — always dark regardless of color scheme.
    static let faceplate     = Color(red: 19/255,  green: 21/255,  blue: 20/255)
    /// Off-white primary text #dcddcb.
    static let textPrimary   = Color(red: 220/255, green: 221/255, blue: 203/255)
    /// Muted sage secondary text / labels #969a8c.
    static let textSecondary = Color(red: 150/255, green: 154/255, blue: 140/255)
    /// Subtle divider / rail #3c403b.
    static let divider       = Color(red: 60/255,  green: 64/255,  blue: 59/255)
    /// Dark button background #303431.
    static let buttonBg      = Color(red: 48/255,  green: 52/255,  blue: 49/255)
    /// Dim button border #545a52.
    static let buttonBorder  = Color(red: 84/255,  green: 90/255,  blue: 82/255)
    /// Badge / inset background #232725.
    static let badgeBg       = Color(red: 35/255,  green: 39/255,  blue: 37/255)

    // MARK: Preset keys

    /// Saved preset button background #464b3e.
    static let presetSavedBg  = Color(red: 70/255, green: 75/255, blue: 62/255)
    /// Unlit pilot light #565c52.
    static let presetDimLight = Color(red: 86/255, green: 92/255, blue: 82/255)

    // MARK: Glass

    /// Near-black dial window glass.
    static let dialGlass = Color(red: 13/255, green: 20/255, blue: 22/255)

    // MARK: Needle

    static let needle = Color(red: 242/255, green: 242/255, blue: 238/255)

    // MARK: Decade backlights (accent colors)

    /// Warm amber — 1960–1969.
    static let backlight60s = Color(red: 214/255, green: 136/255, blue: 72/255)   // #d68848
    /// Cool blue — 1970–1979.
    static let backlight70s = Color(red: 95/255,  green: 211/255, blue: 224/255)  // #5fd3e0

    // MARK: Helpers

    static func backlight(for year: Int) -> Color {
        year >= 1970 ? backlight70s : backlight60s
    }

    // MARK: Typography

    /// Wide technical sans for faceplate labels and section headers.
    /// Uses DIN Alternate Bold — a system font with the right industrial/70s equipment feel.
    static func faceplateLabel(size: CGFloat) -> Font {
        .custom("DINAlternate-Bold", size: size)
    }
}
