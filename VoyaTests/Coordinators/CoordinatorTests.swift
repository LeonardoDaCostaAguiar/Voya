import XCTest
@testable import Voya

@MainActor
final class CoordinatorTests: XCTestCase {
    func testAppCoordinatorStartsOnRideTab() throws {
        let sut = AppCoordinator(environment: try AppEnvironment.stubbed(ticks: ImmediateTickSource()))
        XCTAssertEqual(sut.selectedTab, .ride)
        XCTAssertTrue(sut.environment.usesStubs)
    }

    func testRideCoordinatorStartsWithoutSummary() throws {
        let sut = RideCoordinator(environment: try AppEnvironment.stubbed(ticks: ImmediateTickSource()))
        XCTAssertNil(sut.summary)
        XCTAssertTrue(sut.usesMapPlaceholder)
        XCTAssertEqual(sut.viewModel.status, .idle)
    }

    func testCompletedTripPresentsSummaryAndFinishResets() throws {
        let sut = RideCoordinator(environment: try AppEnvironment.stubbed(ticks: ImmediateTickSource()))
        let summary = makeSummary()
        sut.viewModel.onFeedbackFinished?(summary)
        XCTAssertEqual(sut.summary, summary)
        sut.finishSummary()
        XCTAssertNil(sut.summary)
        XCTAssertEqual(sut.viewModel.status, .idle)
    }

    func testFullRideThroughFieldsShowsSummary() async throws {
        let sut = RideCoordinator(environment: try AppEnvironment.stubbed(ticks: ImmediateTickSource()))
        await sut.viewModel.loadLocation()
        XCTAssertEqual(sut.viewModel.originField.text, "Avenida Paulista, 1000, São Paulo")
        let suggestions = try await StubPlacesService().suggestions(for: "abc", near: nil, languageCode: "pt-BR")
        await sut.viewModel.destinationField.select(try XCTUnwrap(suggestions.first))
        await sut.viewModel.selectionTask?.value
        XCTAssertEqual(sut.viewModel.status, .quoted)
        await sut.viewModel.requestCar()
        await sut.viewModel.motionTask?.value
        XCTAssertEqual(sut.viewModel.status, .vehicleArrived)
        sut.viewModel.startTrip()
        await sut.viewModel.motionTask?.value
        XCTAssertNil(sut.summary)
        XCTAssertTrue(sut.viewModel.awaitingFeedback)
        sut.viewModel.submitFeedback(liked: true)
        let summary = try XCTUnwrap(sut.summary)
        XCTAssertEqual(summary.destinationName, StubPlacesService.places[0].title)
        XCTAssertEqual(summary.liked, true)
        sut.finishSummary()
        XCTAssertEqual(sut.viewModel.status, .idle)
        XCTAssertEqual(sut.viewModel.destinationField.text, "")
    }

    func testDislikingTheTripStillPresentsSummary() async throws {
        let sut = RideCoordinator(environment: try AppEnvironment.stubbed(ticks: ImmediateTickSource()))
        await sut.viewModel.loadLocation()
        let suggestions = try await StubPlacesService().suggestions(for: "abc", near: nil, languageCode: "pt-BR")
        await sut.viewModel.destinationField.select(try XCTUnwrap(suggestions.first))
        await sut.viewModel.selectionTask?.value
        await sut.viewModel.requestCar()
        await sut.viewModel.motionTask?.value
        sut.viewModel.startTrip()
        await sut.viewModel.motionTask?.value
        XCTAssertNil(sut.summary)
        sut.viewModel.submitFeedback(liked: false)
        XCTAssertEqual(try XCTUnwrap(sut.summary).liked, false)
    }

    func testHistoryCoordinatorPushesAndDeletes() throws {
        let environment = try AppEnvironment.stubbed(ticks: ImmediateTickSource())
        let trip = makeSummary()
        try environment.trips.save(trip)
        let sut = HistoryCoordinator(environment: environment)
        sut.viewModel.load()
        XCTAssertEqual(sut.viewModel.trips, [trip])
        sut.viewModel.select(trip)
        XCTAssertEqual(sut.path, [trip])
        sut.path.removeAll()
        sut.show(trip)
        sut.delete(trip)
        XCTAssertTrue(sut.path.isEmpty)
        XCTAssertTrue(sut.viewModel.trips.isEmpty)
        XCTAssertTrue(try environment.trips.fetchAll().isEmpty)
    }

    func testEnvironmentDetectsTestingAndUsesStubs() throws {
        XCTAssertTrue(try AppEnvironment.current().usesStubs)
    }

    func testFallbackEnvironmentHasNoContainer() {
        let environment = AppEnvironment.fallback()
        XCTAssertNil(environment.container)
        XCTAssertFalse(environment.usesStubs)
    }
}
