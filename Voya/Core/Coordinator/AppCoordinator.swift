import SwiftUI

@MainActor
final class AppCoordinator: ObservableObject {
    enum Tab: Hashable {
        case ride
        case history
        case settings
    }

    @Published var selectedTab: Tab = .ride

    let environment: AppEnvironment
    let rideCoordinator: RideCoordinator
    let historyCoordinator: HistoryCoordinator
    let settingsCoordinator: SettingsCoordinator

    init(environment: AppEnvironment, rideViewModel: RideViewModel? = nil) {
        self.environment = environment
        self.rideCoordinator = RideCoordinator(environment: environment, viewModel: rideViewModel)
        self.historyCoordinator = HistoryCoordinator(environment: environment)
        self.settingsCoordinator = SettingsCoordinator(environment: environment)
    }
}

struct AppCoordinatorView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject private var rideViewModel: RideViewModel
    @Environment(\.haptics) private var haptics
    @Environment(\.voyaReduceMotion) private var reduceMotion

    init(coordinator: AppCoordinator) {
        _coordinator = ObservedObject(wrappedValue: coordinator)
        _rideViewModel = ObservedObject(wrappedValue: coordinator.rideCoordinator.viewModel)
    }

    var body: some View {
        ZStack {
            TabView(selection: $coordinator.selectedTab) {
                RideCoordinatorView(coordinator: coordinator.rideCoordinator)
                    .tabEntrance()
                    .tabItem {
                        Label {
                            Text(L10n.tabRide)
                        } icon: {
                            Image(systemName: "car.fill")
                        }
                    }
                    .tag(AppCoordinator.Tab.ride)

                HistoryCoordinatorView(
                    coordinator: coordinator.historyCoordinator,
                    onRequestRide: { coordinator.selectedTab = .ride }
                )
                    .tabEntrance()
                    .tabItem {
                        Label {
                            Text(L10n.tabHistory)
                        } icon: {
                            Image(systemName: "clock.arrow.circlepath")
                        }
                    }
                    .tag(AppCoordinator.Tab.history)

                SettingsCoordinatorView(coordinator: coordinator.settingsCoordinator)
                    .tabEntrance()
                    .tabItem {
                        Label {
                            Text(L10n.tabSettings)
                        } icon: {
                            Image(systemName: "gearshape.fill")
                    }
                }
                .tag(AppCoordinator.Tab.settings)
            }
            .background(Palette.background.color)
            .accessibilityHidden(rideViewModel.isIdentifyingAddress || rideViewModel.siriRequest != nil)
            .animation(reduceMotion ? nil : Motion.screen, value: coordinator.selectedTab)
            .onChange(of: coordinator.selectedTab) {
                haptics.play(.selection)
            }
            .onChange(of: rideViewModel.status) { _, status in
                if status == .vehicleApproaching || status == .vehicleArrived {
                    coordinator.selectedTab = .ride
                }
            }
            if let siriRequest = rideViewModel.siriRequest {
                SiriRequestLockView(state: siriRequest)
                    .transition(.opacity)
                    .zIndex(2)
            }
            if rideViewModel.isIdentifyingAddress {
                LoadingView(
                    phase: rideViewModel.identificationPhase,
                    error: rideViewModel.identificationError,
                    onCancel: { rideViewModel.cancelIdentification() },
                    onRetry: { rideViewModel.retryIdentification() }
                )
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .animation(reduceMotion ? nil : Motion.landing, value: rideViewModel.isIdentifyingAddress)
        .animation(reduceMotion ? nil : Motion.landing, value: rideViewModel.siriRequest != nil)
    }
}

struct RideCoordinatorView: View {
    @ObservedObject var coordinator: RideCoordinator
    @ObservedObject private var viewModel: RideViewModel

    init(coordinator: RideCoordinator) {
        _coordinator = ObservedObject(wrappedValue: coordinator)
        _viewModel = ObservedObject(wrappedValue: coordinator.viewModel)
    }

    var body: some View {
        NavigationStack {
            RideView(
                viewModel: coordinator.viewModel,
                usesMapPlaceholder: coordinator.usesMapPlaceholder
            )
            .navigationTitle(Text(verbatim: "Voya"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VoyaLogo()
                }
            }
            .toolbarBackground(Palette.background.color, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar(viewModel.showsTabBar ? .visible : .hidden, for: .tabBar)
        }
        .sheet(item: $coordinator.summary) { summary in
            TripSummaryView(summary: summary, onDone: coordinator.finishSummary)
                .interactiveDismissDisabled()
        }
    }
}

struct SettingsCoordinatorView: View {
    @ObservedObject var coordinator: SettingsCoordinator

    var body: some View {
        NavigationStack {
            SettingsView(viewModel: coordinator.viewModel, settings: coordinator.viewModel.settings)
                .toolbar(.hidden, for: .navigationBar)
        }
    }
}

struct HistoryCoordinatorView: View {
    @ObservedObject var coordinator: HistoryCoordinator
    var onRequestRide: (() -> Void)?

    var body: some View {
        NavigationStack(path: $coordinator.path) {
            HistoryView(viewModel: coordinator.viewModel, onRequestRide: onRequestRide)
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: TripSummary.self) { trip in
                    TripDetailView(trip: trip, onDelete: { coordinator.delete(trip) })
                }
        }
    }
}
