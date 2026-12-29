import Foundation
import Combine

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published private(set) var report = UsageReport.make(from: [])
    @Published private(set) var pointsBalance = 0
    @Published var errorKey: L10n?

    let settings: AppSettings

    private let repository: TripRepository
    private let points: PointsStoring
    private let now: () -> Date

    init(
        settings: AppSettings,
        repository: TripRepository,
        points: PointsStoring = InMemoryPointsStore(),
        now: @escaping () -> Date = Date.init
    ) {
        self.settings = settings
        self.repository = repository
        self.points = points
        self.pointsBalance = points.balance
        self.now = now
    }

    func reload() {
        pointsBalance = points.balance
        do {
            report = UsageReport.make(from: try repository.fetchAll(), now: now())
            errorKey = nil
        } catch {
            errorKey = .errorGeneric
        }
    }
}
