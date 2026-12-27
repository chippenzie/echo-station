import SwiftUI

// MARK: - BrowserStep

/// Where the listener is in the Library tab's station browser.
enum BrowserStep: Hashable {
    case menu
    case years
    case year(Int)
    case cities
    case city(String)
    case stations
    case station(id: String, name: String)

    var title: String {
        switch self {
        case .menu: "Browse Stations"
        case .years: "By Year"
        case .year(let year): String(year)
        case .cities: "By City"
        case .city(let city): city
        case .stations: "By Station"
        case .station(_, let name): name
        }
    }

    /// The step the back button returns to; nil on the first step.
    var previous: BrowserStep? {
        switch self {
        case .menu: nil
        case .years, .cities, .stations: .menu
        case .year: .years
        case .city: .cities
        case .station: .stations
        }
    }
}

// MARK: - BrowserHeader

/// The step's title. Past the first step, it is also the back button.
struct BrowserHeader: View {
    @Binding var step: BrowserStep
    let showsDivider: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showsDivider {
                Rectangle()
                    .fill(EchoTheme.divider)
                    .frame(height: 1)
            }
            if let previous = step.previous {
                Button { step = previous } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "chevron.left")
                            .font(.footnote.bold())
                            .foregroundStyle(EchoTheme.textPrimary)
                        title
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(step.title), back to \(previous.title)")
            } else {
                title
                    .frame(minHeight: 44)
                    .accessibilityLabel(step.title)
            }
        }
        .listRowInsets(SettingsMetrics.rowInsets)
    }

    private var title: some View {
        Text(step.title.uppercased())
            .font(EchoTheme.faceplateLabel(size: 11))
            .foregroundStyle(EchoTheme.textSecondary)
            .kerning(1.2)
    }
}

// MARK: - BrowserMenuRow

/// A row that leads to the browser's next step.
struct BrowserMenuRow: View {
    let title: String
    var titleColor: Color = EchoTheme.textPrimary
    var detail: String?
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Text(title)
                    .fontWeight(.bold)
                    .foregroundStyle(titleColor)
                Spacer(minLength: 0)
                if let detail {
                    Text(detail)
                        .font(.system(.footnote, design: .monospaced))
                        .foregroundStyle(EchoTheme.textSecondary)
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.bold())
                    .foregroundStyle(EchoTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
