import XCTest
import SwiftData
@testable import Voya

@MainActor
final class TripRepositoryTests: XCTestCase {
    private var container: ModelContainer!
    private var sut: SwiftDataTripRepository!

    override func setUp() async throws {
        container = try PersistenceController.makeContainer(inMemory: true)
        sut = SwiftDataTripRepository(context: container.mainContext)
    }

    func testSaveAndFetchRoundTrip() throws {
        let summary = makeSummary()
        try sut.save(summary)
        let fetched = try sut.fetchAll()
        XCTAssertEqual(fetched, [summary])
    }

    func testMemoryTripRepositoryRoundTrip() throws {
        let memory = MemoryTripRepository()
        let summary = makeSummary()
        try memory.save(summary)
        XCTAssertEqual(try memory.fetchAll(), [summary])
        try memory.delete(id: summary.id)
        XCTAssertTrue(try memory.fetchAll().isEmpty)
    }

    func testFetchSortedByMostRecentFirst() throws {        let older = makeSummary(endedAt: Date(timeIntervalSince1970: 1_000))
        let newer = makeSummary(endedAt: Date(timeIntervalSince1970: 2_000))
        try sut.save(older)
        try sut.save(newer)
        XCTAssertEqual(try sut.fetchAll().map(\.id), [newer.id, older.id])
    }

    func testDeleteRemovesOnlyMatching() throws {
        let first = makeSummary()
        let second = makeSummary()
        try sut.save(first)
        try sut.save(second)
        try sut.delete(id: first.id)
        XCTAssertEqual(try sut.fetchAll().map(\.id), [second.id])
    }

    func testDeleteAll() throws {
        try sut.save(makeSummary())
        try sut.save(makeSummary())
        try sut.deleteAll()
        XCTAssertTrue(try sut.fetchAll().isEmpty)
    }

    func testStatusPersistence() throws {
        let summary = makeSummary(status: .emergencyStopped)
        try sut.save(summary)
        XCTAssertEqual(try sut.fetchAll().first?.status, .emergencyStopped)
    }

    func testRecordUnknownStatusFallsBackToCompleted() {
        let record = TripRecord(summary: makeSummary())
        record.statusRaw = "invalid"
        XCTAssertEqual(record.summary.status, .completed)
    }

    func testCategoryPaymentPointsSavingsAndFeedbackRoundTrip() throws {
        var summary = makeSummary()
        summary.category = .aurora
        summary.paymentTitle = "Cartão Voya \u{2022}\u{2022}\u{2022}\u{2022} 4821"
        summary.pointsEarned = 48
        summary.savedAmount = 7.5
        summary.liked = true
        try sut.save(summary)
        XCTAssertEqual(try sut.fetchAll(), [summary])
    }

    func testUpdateFeedbackChangesOnlyMatchingTrip() throws {
        let first = makeSummary()
        let second = makeSummary()
        try sut.save(first)
        try sut.save(second)
        try sut.updateFeedback(id: first.id, liked: false)
        let fetched = try sut.fetchAll()
        XCTAssertEqual(fetched.count, 2)
        XCTAssertEqual(try XCTUnwrap(fetched.first { $0.id == first.id }).liked, false)
        XCTAssertNil(try XCTUnwrap(fetched.first { $0.id == second.id }).liked)
    }

    func testRecordUnknownCategoryFallsBackToComfort() {
        let record = TripRecord(summary: makeSummary())
        record.categoryRaw = "invalid"
        XCTAssertEqual(record.summary.category, .comfort)
    }

    func testEmptyRepositoryReturnsNoTrips() throws {
        XCTAssertTrue(try sut.fetchAll().isEmpty)
    }
}
