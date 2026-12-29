import Foundation

@MainActor
final class RideCoordinator: ObservableObject {
    @Published var summary: TripSummary?

    let viewModel: RideViewModel
    private let environment: AppEnvironment

    init(environment: AppEnvironment, viewModel: RideViewModel? = nil) {
        self.environment = environment
        self.viewModel = viewModel ?? environment.makeRideViewModel()
        self.viewModel.onFeedbackFinished = { [weak self] summary in
            self?.summary = summary
        }
    }

    var usesMapPlaceholder: Bool {
        environment.usesStubs && !ProcessInfo.processInfo.arguments.contains("-uitesting-real-map")
    }

    func finishSummary() {
        summary = nil
        viewModel.reset()
    }
}
