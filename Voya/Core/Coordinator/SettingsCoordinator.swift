import Foundation

@MainActor
final class SettingsCoordinator: ObservableObject {
    let viewModel: SettingsViewModel

    init(environment: AppEnvironment) {
        viewModel = SettingsViewModel(settings: environment.settings, repository: environment.trips, points: environment.points)
    }
}
