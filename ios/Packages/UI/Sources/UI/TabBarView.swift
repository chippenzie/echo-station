import SwiftUI

// MARK: - TabBarView
// Figma node 2003:9: text-only tabs with an accent underline on the active one.

struct TabBarView: View {
    @Binding var selection: AppTab
    let accentColor: Color

    /// Extends each tab's tap area sideways, past its label.
    private static let tapPadding: CGFloat = 28

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(EchoTheme.divider)
                .frame(height: 1)
                .padding(.horizontal, 24)

            // Figma: equal gaps between labels, which start 43 pt from the left edge
            // and end 62 pt from the right edge.
            HStack(spacing: 0) {
                tabButton(.radio)
                Spacer(minLength: 0)
                tabButton(.library)
                Spacer(minLength: 0)
                tabButton(.settings)
            }
            .padding(.leading, 43 - Self.tapPadding)
            .padding(.trailing, 62 - Self.tapPadding)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isSelected = selection == tab
        return Button {
            selection = tab
        } label: {
            Text(tab.rawValue.uppercased())
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .kerning(0.6)
                .foregroundStyle(isSelected ? EchoTheme.textPrimary : EchoTheme.textSecondary)
                .fixedSize()
                // Underline sits 7 pt below the label.
                .overlay(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(accentColor)
                        .frame(height: 2)
                        .offset(y: 9)
                        .opacity(isSelected ? 1 : 0)
                }
                .padding(.horizontal, Self.tapPadding)
                .frame(height: 47)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.rawValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
