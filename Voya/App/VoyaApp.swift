import AppIntents
import SwiftData
import SwiftUI

@main
struct VoyaApp: App {
    @StateObject private var coordinator: AppCoordinator
    @State private var showsSplash = SplashConfiguration.isEnabled() && VoyaRideSession.shared.viewModel.status == .idle

    @MainActor
    init() {
        Appearance.configure()
        VoyaAppShortcuts.updateAppShortcutParameters()
        let session = VoyaRideSession.shared
        let coordinator = AppCoordinator(environment: session.environment, rideViewModel: session.viewModel)
        _coordinator = StateObject(wrappedValue: coordinator)
    }

    var body: some Scene {
        WindowGroup {
            VoyaSceneRootView(coordinator: coordinator, showsSplash: $showsSplash)
        }
    }
}

private struct VoyaSceneRootView: View {
    @ObservedObject var coordinator: AppCoordinator
    @Binding var showsSplash: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(coordinator: AppCoordinator, showsSplash: Binding<Bool>) {
        self.coordinator = coordinator
        _showsSplash = showsSplash
    }

    private var forcesReduceMotion: Bool {
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.contains("-uitesting") && !arguments.contains("-show-splash")
    }

    var body: some View {
        ZStack {
            rootContent
                .accessibilityHidden(showsSplash)
                .opacity(showsSplash ? 0 : 1)
                .animation(reduceMotion || forcesReduceMotion ? nil : Motion.entrance, value: showsSplash)
            if showsSplash {
                SplashView(onFinished: finishSplash)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .environment(\.voyaReduceMotion, reduceMotion || forcesReduceMotion)
        .task {
            guard showsSplash else { return }
            try? await Task.sleep(for: .seconds(SplashConfiguration.watchdogSeconds))
            guard !Task.isCancelled else { return }
            finishSplash()
        }
        .statusBar(hidden: showsSplash)
        .persistentSystemOverlays(.automatic)
    }

    @ViewBuilder
    private var rootContent: some View {
        if let container = coordinator.environment.container {
            RootContentView(coordinator: coordinator, settings: coordinator.environment.settings)
                .modelContainer(container)
        } else {
            RootContentView(coordinator: coordinator, settings: coordinator.environment.settings)
        }
    }

    private func finishSplash() {
        guard showsSplash else { return }
        guard !reduceMotion, !forcesReduceMotion else {
            showsSplash = false
            return
        }
        withAnimation(Motion.entrance) {
            showsSplash = false
        }
    }
}

struct RootContentView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var settings: AppSettings

    var body: some View {
        AppCoordinatorView(coordinator: coordinator)
            .tint(Palette.accent.color)
            .preferredColorScheme(settings.appearance.colorScheme)
            .environment(\.unitSystem, settings.units)
            .environment(\.haptics, coordinator.environment.haptics)
    }
}
