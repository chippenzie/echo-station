import SwiftUI

// MARK: - ScreenHeader

/// The faceplate title and hairline at the top of the Library and Settings tabs.
struct ScreenHeader: View {
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title.uppercased())
                .font(EchoTheme.faceplateLabel(size: 18))
                .foregroundStyle(EchoTheme.textPrimary)
                .kerning(2.2)
                .accessibilityLabel(title)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 24)
                .padding(.top, 6)
                .padding(.bottom, 8)

            Rectangle()
                .fill(EchoTheme.divider)
                .frame(height: 0.5)
                .padding(.horizontal, 24)
        }
    }
}
