import SwiftUI

// MARK: - AppTab

enum AppTab: String, CaseIterable, Identifiable {
    case radio = "Radio"
    case library = "Library"
    case settings = "Settings"

    var id: Self { self }
}

// MARK: - RootTabView

/// The app's top level: the selected tab's screen with the tab bar below it.
public struct RootTabView: View {
    @State private var selection: AppTab = .radio
    // Held here, so the Library tab keeps its place and search when you switch tabs.
    @State private var libraryStep: BrowserStep = .menu
    @State private var librarySearch = ""
    private let vm = RadioViewModel.shared

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            Group {
                switch selection {
                case .radio: RadioView()
                case .library: LibraryView(step: $libraryStep, searchText: $librarySearch)
                case .settings: SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            TabBarView(selection: $selection, accentColor: EchoTheme.backlight(for: vm.selectedYear))
        }
        // The keyboard covers the tab bar instead of pushing it up over the Library's search results.
        .ignoresSafeArea(.keyboard)
        .background(EchoTheme.faceplate.ignoresSafeArea())
        // Loaded here rather than in RadioView, so leaving the Radio tab can't cancel it.
        .task { await vm.load() }
    }
}
