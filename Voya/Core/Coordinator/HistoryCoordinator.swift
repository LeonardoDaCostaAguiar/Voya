import Foundation
import Combine

@MainActor
final class HistoryCoordinator: ObservableObject {
    @Published var path: [TripSummary] = []

    let viewModel: HistoryViewModel

    init(environment: AppEnvironment) {
        viewModel = HistoryViewModel(repository: environment.trips)
        viewModel.onSelect = { [weak self] trip in
            self?.show(trip)
        }
    }

    func show(_ trip: TripSummary) {
        path.append(trip)
    }

    func delete(_ trip: TripSummary) {
        viewModel.delete(trip)
        path.removeAll()
    }
}
