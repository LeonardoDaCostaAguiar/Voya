import CoreLocation
import XCTest
@testable import Voya

final class SimulationServicesTests: XCTestCase {
    func testClockTickSourceYieldsTicks() async {
        let source = ClockTickSource(speedUp: 1000)
        let count = await withTaskGroup(of: Int?.self) { group in
            group.addTask {
                var ticks = 0
                for await _ in source.ticks(every: 1) {
                    ticks += 1
                    if ticks == 3 { break }
                }
                return ticks
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
        XCTAssertEqual(count, 3)
    }

    func testLocationAuthorizationPolicy() {
        XCTAssertTrue(LocationAuthorizationPolicy.shouldRequestAlways(status: .authorizedWhenInUse))
        XCTAssertFalse(LocationAuthorizationPolicy.shouldRequestAlways(status: .authorizedAlways))
        XCTAssertFalse(LocationAuthorizationPolicy.shouldRequestAlways(status: .notDetermined))
        XCTAssertFalse(LocationAuthorizationPolicy.shouldRequestAlways(status: .denied))
        XCTAssertFalse(LocationAuthorizationPolicy.shouldRequestAlways(status: .restricted))
        XCTAssertTrue(LocationAuthorizationPolicy.canTrackInBackground(status: .authorizedWhenInUse))
        XCTAssertTrue(LocationAuthorizationPolicy.canTrackInBackground(status: .authorizedAlways))
        XCTAssertFalse(LocationAuthorizationPolicy.canTrackInBackground(status: .notDetermined))
        XCTAssertFalse(LocationAuthorizationPolicy.canTrackInBackground(status: .denied))
        XCTAssertFalse(LocationAuthorizationPolicy.canTrackInBackground(status: .restricted))
    }

    func testSimulationConfigDerivedValues() {
        let config = SimulationConfig(speedMetersPerSecond: 14, timeScale: 4, tickInterval: 1)
        XCTAssertEqual(config.secondsPerTick, 4)
        XCTAssertEqual(config.metersPerTick, 56)
        let standard = SimulationConfig.standard
        XCTAssertEqual(standard.speedMetersPerSecond, 14)
        XCTAssertEqual(standard.tickInterval, 0.25)
        XCTAssertEqual(standard.secondsPerTick, 1, accuracy: 0.0001)
        XCTAssertEqual(standard.metersPerTick, 14, accuracy: 0.0001)
        let fast = SimulationConfig.uiTestingFast
        XCTAssertEqual(fast.tickInterval, standard.tickInterval)
        XCTAssertEqual(fast.metersPerTick, standard.metersPerTick * 10, accuracy: 0.0001)
    }

    func testStraightLineRoute() {
        let origin = Coordinate(latitude: -23.56, longitude: -46.65)
        let destination = origin.offset(distanceMeters: 2000, bearingDegrees: 45)
        let route = StraightLineDirectionsService.makeRoute(from: origin, to: destination)
        XCTAssertEqual(route.points.count, StraightLineDirectionsService.steps + 1)
        XCTAssertEqual(route.points.first, origin)
        XCTAssertEqual(route.distanceMeters, 2000, accuracy: 1)
        XCTAssertEqual(RouteTracker(points: route.points).totalDistance, 2000, accuracy: 5)
    }

    func testStubPlacesRoundTrip() async throws {
        let service = StubPlacesService()
        let suggestions = try await service.suggestions(for: "abc", near: nil, languageCode: "en")
        XCTAssertEqual(suggestions.count, StubPlacesService.places.count)
        let place = try await service.place(for: XCTUnwrap(suggestions.dropFirst().first), languageCode: "en")
        XCTAssertEqual(place, try XCTUnwrap(StubPlacesService.places.dropFirst().first))
    }

    func testStubPlaceUnknownThrows() async {
        do {
            _ = try await StubPlacesService().place(for: PlaceSuggestion(id: "x", primaryText: "", secondaryText: ""), languageCode: "en")
            XCTFail("Expected error")
        } catch {
            XCTAssertEqual(error as? VoyaError, .noResults)
        }
    }

    func testVoyaErrorMessages() {
        XCTAssertEqual(VoyaError.network.message, .errorNetwork)
        XCTAssertEqual(VoyaError.noRoute.message, .errorNoRoute)
        XCTAssertEqual(VoyaError.noResults.message, .errorNoResults)
        XCTAssertEqual(VoyaError.locationDenied.message, .errorLocationDenied)
        XCTAssertEqual(VoyaError.locationUnavailable.message, .errorLocationUnavailable)
        XCTAssertEqual(VoyaError.saveFailed.message, .errorSaveFailed)
        XCTAssertEqual(VoyaError.unknown.message, .errorGeneric)
        XCTAssertEqual(VoyaError.message(for: URLError(.timedOut)), .errorNetwork)
        XCTAssertEqual(VoyaError.message(for: NSError(domain: "x", code: 1)), .errorGeneric)
    }
}
