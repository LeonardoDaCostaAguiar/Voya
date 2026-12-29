import XCTest
@testable import Voya

@MainActor
final class HistorySummaryDesignFixesTests: XCTestCase {
    func testLoadRecoversAfterFailureWhenRetried() {
        let repository = FlakyTripRepository(failuresBeforeSuccess: 1)
        let sut = HistoryViewModel(repository: repository)
        sut.load()
        XCTAssertEqual(sut.errorKey, .errorGeneric)
        XCTAssertTrue(sut.trips.isEmpty)
        sut.load()
        XCTAssertEqual(sut.trips.count, 1)
    }

    func testLoadFailurePersistsWhenRetryAlsoFails() {
        let sut = HistoryViewModel(repository: FailingTripRepository())
        sut.load()
        sut.load()
        XCTAssertEqual(sut.errorKey, .errorGeneric)
        XCTAssertTrue(sut.trips.isEmpty)
    }

    func testReloadRecoversReportAfterFailureWhenRetried() {
        let repository = FlakyTripRepository(failuresBeforeSuccess: 1)
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let sut = SettingsViewModel(settings: AppSettings.ephemeral(), repository: repository, now: { now })
        sut.reload()
        XCTAssertEqual(sut.errorKey, .errorGeneric)
        XCTAssertTrue(sut.report.isEmpty)
        sut.reload()
        XCTAssertEqual(sut.report.totalTrips, 1)
    }

    func testSummaryTitleByStatus() {
        XCTAssertEqual(TripStatus.completed.summaryTitle, .summaryTitle)
        XCTAssertEqual(TripStatus.canceled.summaryTitle, .historyStatusCanceled)
        XCTAssertEqual(TripStatus.emergencyStopped.summaryTitle, .historyStatusEmergency)
    }

    func testSummaryTitleDiffersFromStatusTitleForCompletedTrips() {
        XCTAssertEqual(TripStatus.completed.title, .historyStatusCompleted)
        XCTAssertNotEqual(TripStatus.completed.summaryTitle, TripStatus.completed.title)
    }

    func testStatusIconsByStatus() {
        XCTAssertEqual(TripStatus.completed.icon, "checkmark.circle.fill")
        XCTAssertEqual(TripStatus.canceled.icon, "xmark.circle.fill")
        XCTAssertEqual(TripStatus.emergencyStopped.icon, "exclamationmark.octagon.fill")
    }
}

final class FlakyTripRepository: TripRepository {
    private var failuresRemaining: Int
    private var stored: [TripSummary]

    init(failuresBeforeSuccess: Int) {
        self.failuresRemaining = failuresBeforeSuccess
        self.stored = [makeSummary()]
    }

    func save(_ summary: TripSummary) throws {
        stored.append(summary)
    }

    func fetchAll() throws -> [TripSummary] {
        if failuresRemaining > 0 {
            failuresRemaining -= 1
            throw VoyaError.unknown
        }
        return stored.sorted { $0.endedAt > $1.endedAt }
    }

    func delete(id: UUID) throws {
        stored.removeAll { $0.id == id }
    }

    func deleteAll() throws {
        stored.removeAll()
    }

    func updateFeedback(id: UUID, liked: Bool) throws {
        guard let index = stored.firstIndex(where: { $0.id == id }) else { return }
        stored[index].liked = liked
    }
}
