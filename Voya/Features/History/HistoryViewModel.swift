import Foundation
import Combine

@MainActor
final class HistoryViewModel: ObservableObject {
    @Published private(set) var trips: [TripSummary] = [] {
        didSet {
            totalSpent = trips.reduce(0) { min($0 + $1.price.moneySanitized, 1_000_000_000) }
            totalSaved = trips.reduce(0) { min($0 + $1.savedAmount.moneySanitized, 1_000_000_000) }
        }
    }
    @Published private(set) var totalSpent: Double = 0
    @Published private(set) var totalSaved: Double = 0
    @Published var errorKey: L10n?

    var onSelect: ((TripSummary) -> Void)?

    private let repository: TripRepository

    init(repository: TripRepository) {
        self.repository = repository
    }

    func load() {
        do {
            trips = try repository.fetchAll()
            errorKey = nil
        } catch {
            errorKey = .errorGeneric
        }
    }

    func delete(_ trip: TripSummary) {
        do {
            try repository.delete(id: trip.id)
            trips.removeAll { $0.id == trip.id }
        } catch {
            errorKey = .errorGeneric
        }
    }

    func select(_ trip: TripSummary) {
        onSelect?(trip)
    }
}
