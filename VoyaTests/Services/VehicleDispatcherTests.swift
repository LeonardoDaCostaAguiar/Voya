import XCTest
@testable import Voya

final class VehicleDispatcherTests: XCTestCase {
    private let user = Coordinate(latitude: -23.5614, longitude: -46.6559)

    func testVehiclesSpawnWithinConfiguredRadius() {
        let sut = VehicleDispatcher()
        for _ in 0..<300 {
            let vehicle = sut.dispatchVehicle(near: user)
            let distance = user.distance(to: vehicle.coordinate)
            XCTAssertLessThanOrEqual(distance, 1801)
            XCTAssertGreaterThanOrEqual(distance, 299)
        }
    }

    func testDeterministicRandomSource() {
        let sut = VehicleDispatcher(minimumRadius: 500, maximumRadius: 2000, random: { $0.lowerBound })
        let vehicle = sut.dispatchVehicle(near: user)
        XCTAssertEqual(user.distance(to: vehicle.coordinate), 500, accuracy: 1)
        XCTAssertEqual(vehicle.code, "VY-1000")
        XCTAssertEqual(vehicle.model, "Voya Aurora")
        XCTAssertEqual(vehicle.bearing, 180, accuracy: 0.001)
        let stub = StubVehicleDispatcher()
        let first = stub.dispatchVehicle(near: user)
        let second = stub.dispatchVehicle(near: user)
        XCTAssertEqual(user.distance(to: first.coordinate), StubVehicleDispatcher.distanceMeters, accuracy: 1)
        XCTAssertEqual(first.coordinate, second.coordinate)
        XCTAssertNotEqual(first.code, second.code)
    }

    func testRandomSpawnPointsVary() {
        let sut = VehicleDispatcher()
        let positions = Set((0..<20).map { _ in sut.dispatchVehicle(near: user).coordinate })
        XCTAssertGreaterThan(positions.count, 1)
    }

    func testVehicleIdentifierIsCode() {
        let vehicle = VehicleDispatcher().dispatchVehicle(near: user)
        XCTAssertEqual(vehicle.id, vehicle.code)
        XCTAssertTrue(vehicle.code.hasPrefix("VY-"))
    }

    func testApproachPolicyAcceptsRoadNearUser() {
        let route = StraightLineDirectionsService.makeRoute(from: user.offset(distanceMeters: 1500, bearingDegrees: 30), to: user)
        XCTAssertTrue(ApproachPolicy.standard.isAcceptable(route: route, origin: user))
    }

    func testApproachPolicyRejectsStartOutsideRadius() {
        let route = StraightLineDirectionsService.makeRoute(from: user.offset(distanceMeters: 2500, bearingDegrees: 30), to: user)
        XCTAssertFalse(ApproachPolicy.standard.isAcceptable(route: route, origin: user))
    }

    func testApproachPolicyRejectsLongDetours() {
        let base = StraightLineDirectionsService.makeRoute(from: user.offset(distanceMeters: 1000, bearingDegrees: 30), to: user)
        let detour = RoutePath(points: base.points, distanceMeters: 8000, durationSeconds: 900)
        XCTAssertFalse(ApproachPolicy.standard.isAcceptable(route: detour, origin: user))
    }

    func testApproachPolicyRejectsEmptyRoute() {
        let route = RoutePath(points: [], distanceMeters: 100, durationSeconds: 10)
        XCTAssertFalse(ApproachPolicy.standard.isAcceptable(route: route, origin: user))
    }

    func testRegressionApproachPolicyRejectsDegenerateRoute() {
        let single = RoutePath(points: [user], distanceMeters: 0, durationSeconds: 0)
        XCTAssertFalse(ApproachPolicy.standard.isAcceptable(route: single, origin: user))
        let zero = RoutePath(points: [user, user], distanceMeters: 0, durationSeconds: 0)
        XCTAssertFalse(ApproachPolicy.standard.isAcceptable(route: zero, origin: user))
    }
}
