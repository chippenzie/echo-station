import SwiftUI

// MARK: - YearStripView

public struct YearStripView: View {
    let years: [Int]
    @Binding var selectedYear: Int
    let accentColor: Color
    /// Years in which the currently tuned station has content; shown underlined.
    let stationYears: Set<Int>
    var onSelect: (Int) async -> Void

    public init(
        years: [Int],
        selectedYear: Binding<Int>,
        accentColor: Color,
        stationYears: Set<Int> = [],
        onSelect: @escaping (Int) async -> Void
    ) {
        self.years = years
        self._selectedYear = selectedYear
        self.accentColor = accentColor
        self.stationYears = stationYears
        self.onSelect = onSelect
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(years, id: \.self) { year in
                        YearChip(
                            year: year,
                            isSelected: year == selectedYear,
                            hasStation: stationYears.contains(year),
                            accentColor: accentColor
                        )
                            .onTapGesture { Task { await onSelect(year) } }
                            .id(year)
                    }
                }
                .padding(.horizontal, 16)
            }
            .onAppear { proxy.scrollTo(selectedYear, anchor: .center) }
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
    let hasStation: Bool
    let accentColor: Color

    var body: some View {
        Text(String(year))
            .font(EchoTheme.faceplateLabel(size: 12))
            .foregroundStyle(accentColor.opacity(isSelected ? 1 : 0.4))
            .overlay(alignment: .bottom) {
                if hasStation && !isSelected {
                    Rectangle()
                        .fill(accentColor.opacity(0.7))
                        .frame(height: 1)
                        .offset(y: 3)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(accentColor.opacity(isSelected ? 0.15 : 0))
            )
            .animation(.easeInOut(duration: 0.15), value: isSelected)
    }
}
