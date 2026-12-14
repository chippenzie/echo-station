import SwiftUI

// MARK: - YearStripView

public struct YearStripView: View {
    let years: [Int]
    @Binding var selectedYear: Int
    let accentColor: Color
    var onSelect: (Int) async -> Void

    public init(
        years: [Int],
        selectedYear: Binding<Int>,
        accentColor: Color,
        onSelect: @escaping (Int) async -> Void
    ) {
        self.years = years
        self._selectedYear = selectedYear
        self.accentColor = accentColor
        self.onSelect = onSelect
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(years, id: \.self) { year in
                        YearChip(year: year, isSelected: year == selectedYear, accentColor: accentColor)
                            .onTapGesture { Task { await onSelect(year) } }
                            .id(year)
                    }
                }
                .padding(.horizontal, 16)
            }
            .onChange(of: selectedYear) { _, newYear in
                withAnimation { proxy.scrollTo(newYear, anchor: .center) }
            }
        }
        .frame(height: 40)
    }
}

// MARK: - YearChip

private struct YearChip: View {
    let year: Int
    let isSelected: Bool
    let accentColor: Color

    var body: some View {
        Text(String(year))
            .font(.system(size: 12, weight: isSelected ? .semibold : .regular, design: .monospaced))
            .foregroundStyle(accentColor.opacity(isSelected ? 1 : 0.4))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(accentColor.opacity(isSelected ? 0.15 : 0))
            )
            .animation(.easeInOut(duration: 0.15), value: isSelected)
    }
}
