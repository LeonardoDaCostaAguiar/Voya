import XCTest
@testable import Voya

@MainActor
final class HistoryViewModelTests: XCTestCase {
    func testLoadPublishesTripsNewestFirst() throws {
        let repository = InMemoryTripRepository()
        let older = makeSummary(endedAt: Date(timeIntervalSince1970: 1_000))
        let newer = makeSummary(endedAt: Date(timeIntervalSince1970: 2_000))
        try repository.save(older)
        try repository.save(newer)
        let sut = HistoryViewModel(repository: repository)
        sut.load()
        XCTAssertEqual(sut.trips.map(\.id), [newer.id, older.id])
    }

    func testTotalSpent() throws {
        let repository = InMemoryTripRepository()
        try repository.save(makeSummary(price: 10))
        try repository.save(makeSummary(price: 15.5))
        let sut = HistoryViewModel(repository: repository)
        sut.load()
        XCTAssertEqual(sut.totalSpent, 25.5, accuracy: 0.001)
    }

    func testDeleteRemovesFromRepositoryAndList() throws {
        let repository = InMemoryTripRepository()
        let trip = makeSummary()
        try repository.save(trip)
        let sut = HistoryViewModel(repository: repository)
        sut.load()
        sut.delete(trip)
        XCTAssertTrue(sut.trips.isEmpty)
        XCTAssertTrue(repository.saved.isEmpty)
    }

    func testSelectCallsHandler() {
        let sut = HistoryViewModel(repository: InMemoryTripRepository())
        var selected: TripSummary?
        sut.onSelect = { selected = $0 }
        let trip = makeSummary()
        sut.select(trip)
        XCTAssertEqual(selected, trip)
    }

    func testLoadFailureSetsError() {
        let sut = HistoryViewModel(repository: FailingTripRepository())
        sut.load()
        XCTAssertEqual(sut.errorKey, .errorGeneric)
    }

    func testDeleteFailureSetsError() {
        let sut = HistoryViewModel(repository: FailingTripRepository())
        sut.delete(makeSummary())
        XCTAssertEqual(sut.errorKey, .errorGeneric)
    }
}
