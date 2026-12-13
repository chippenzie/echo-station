import SwiftUI

// MARK: - YearStripView

public struct YearStripView: View {
    let years: [Int]
    @Binding var selectedYear: Int
    var onSelect: (Int) async -> Void

    public init(years: [Int], selectedYear: Binding<Int>, onSelect: @escaping (Int) async -> Void) {
        self.years = years
        self._selectedYear = selectedYear
        self.onSelect = onSelect
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(years, id: \.self) { year in
                        YearChip(year: year, isSelected: year == selectedYear)
                            .onTapGesture {
                                Task { await onSelect(year) }
                            }
                            .id(year)
                    }
                }
                .padding(.horizontal, 16)
            }
            .onChange(of: selectedYear) { _, newYear in
                withAnimation {
                    proxy.scrollTo(newYear, anchor: .center)
                }
            }
        }
        .frame(height: 44)
    }
}

// MARK: - YearChip

private struct YearChip: View {
    let year: Int
    let isSelected: Bool

    var body: some View {
        Text(String(year))
            .font(.system(size: 14, weight: isSelected ? .semibold : .regular, design: .monospaced))
            .foregroundStyle(isSelected ? Color.primary : Color.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? Color.secondary.opacity(0.15) : Color.clear)
            )
            .animation(.easeInOut(duration: 0.15), value: isSelected)
    }
}
