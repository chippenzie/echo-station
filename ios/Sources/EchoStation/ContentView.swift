import SwiftUI
import UI

struct ContentView: View {
    private let vm = RadioViewModel.shared
    @State private var minimumTimeElapsed = false

    /// The splash stays up until the catalog has loaded (or failed) *and* it has been visible for
    /// `minimumDisplay`, since loading the bundled catalog alone is fast enough to make it flash.
    private var showSplash: Bool {
        if case .loading = vm.loadState { return true }
        return !minimumTimeElapsed
    }

    private static let minimumDisplay: Duration = .milliseconds(1500)

    var body: some View {
        ZStack {
            RootTabView()
            if showSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(.easeOut(duration: 0.3), value: showSplash)
        .task {
            try? await Task.sleep(for: Self.minimumDisplay)
            minimumTimeElapsed = true
        }
    }
}

// MARK: - SplashView

/// Shown over the radio while it loads. The background and icon follow the system appearance
/// (assets `SplashBackground` and `SplashIcon` carry light and dark variants). The launch screen
/// shows the same background color, so the hand-off from launch to splash is seamless.
struct SplashView: View {
    var body: some View {
        ZStack {
            Color("SplashBackground").ignoresSafeArea()

            // The group is centered in the area above a bottom inset, which lifts the icon
            // a little higher than the screen's vertical center.
            VStack(spacing: 28) {
                Image("SplashIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 220, height: 220)
                    .accessibilityHidden(true)

                LoadingIndicator()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.bottom, 80)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading")
    }
}

/// "LOADING" with a red dot that is on for one second, off for one second, and so on.
private struct LoadingIndicator: View {
    var body: some View {
        HStack(spacing: 10) {
            Text("LOADING")
                .font(.system(size: 18, weight: .medium, design: .monospaced))
                .tracking(3)
                .foregroundStyle(.primary.opacity(0.75))

            TimelineView(.periodic(from: .now, by: 1)) { context in
                let on = Int(context.date.timeIntervalSinceReferenceDate) % 2 == 0
                Circle()
                    .fill(Color.red)
                    .frame(width: 7, height: 7)
                    .opacity(on ? 1 : 0)
            }
        }
    }
}
