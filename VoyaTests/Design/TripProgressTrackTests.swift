import XCTest
@testable import Voya

final class TripProgressTrackTests: XCTestCase {
    func testFillWidthIsNilAtZeroProgress() {
        XCTAssertNil(TripProgressTrack.fillWidth(progress: 0, availableWidth: 300))
    }

    func testFillWidthIsNilForNegativeProgress() {
        XCTAssertNil(TripProgressTrack.fillWidth(progress: -0.5, availableWidth: 300))
    }

    func testFillWidthIsPositiveAboveZeroProgress() throws {
        let width = try XCTUnwrap(TripProgressTrack.fillWidth(progress: 0.5, availableWidth: 300))
        XCTAssertGreaterThan(width, 0)
    }

    func testFillWidthNeverExceedsAvailableWidth() throws {
        let width = try XCTUnwrap(TripProgressTrack.fillWidth(progress: 1, availableWidth: 300))
        XCTAssertLessThanOrEqual(width, 300)
    }

    func testEndpointCenterIsFivePointsFromTheRightEdge() {
        XCTAssertEqual(TripProgressTrack.endpointCenterX(availableWidth: 300), 295)
        XCTAssertEqual(TripProgressTrack.endpointCenterX(availableWidth: 44), 39)
    }

    func testEndpointCenterNeverLeavesTheTrack() {
        XCTAssertEqual(TripProgressTrack.endpointCenterX(availableWidth: 0), 5)
        XCTAssertEqual(TripProgressTrack.endpointCenterX(availableWidth: 8), 5)
    }

    func testEndpointSitsAheadOfTheFillAtFullProgress() throws {
        let fill = try XCTUnwrap(TripProgressTrack.fillWidth(progress: 1, availableWidth: 300))
        XCTAssertLessThan(fill, TripProgressTrack.endpointCenterX(availableWidth: 300))
    }

    func testGlideMatchesTheUpdateGateWithinAPhase() {
        let duration = TripProgressGlide.duration(
            fromPhase: .inTrip,
            toPhase: .inTrip,
            fromProgress: 0.16,
            toProgress: 0.2
        )
        XCTAssertEqual(duration, TripProgressGlide.steadyDuration)
        XCTAssertEqual(duration, 0.5)
    }

    func testGlideIsShortAcrossAPhaseChange() {
        let duration = TripProgressGlide.duration(
            fromPhase: .inTrip,
            toPhase: .completed,
            fromProgress: 0.97,
            toProgress: 1
        )
        XCTAssertEqual(duration, TripProgressGlide.transitionDuration)
    }

    func testGlideNeverSlidesBackward() {
        let duration = TripProgressGlide.duration(
            fromPhase: .approaching,
            toPhase: .arrived,
            fromProgress: 1,
            toProgress: 0
        )
        XCTAssertEqual(duration, 0)
    }

    func testGlideSnapsWhilePaused() {
        let duration = TripProgressGlide.duration(
            fromPhase: .paused,
            toPhase: .paused,
            fromProgress: 0.4,
            toProgress: 0.41
        )
        XCTAssertEqual(duration, 0)
    }

    func testRegressionRoofLightSitsOnTheCarRoof() {
        let center = TripProgressTrack.roofLightCenterX(carLeadingX: 100)
        XCTAssertGreaterThan(center, 100)
        XCTAssertLessThan(center, 144)
        XCTAssertEqual(center, 125.52, accuracy: 0.01)
        XCTAssertLessThan(TripProgressTrack.roofLightHeight, 22)
        XCTAssertGreaterThan(TripProgressTrack.roofLightHeight, TripProgressTrack.roofLightWidth)
    }

    func testRegressionSupportLightAlternatesWithEachPercentUpdate() {
        XCTAssertTrue(SupportLightPulse.isOn(percent: 62))
        XCTAssertFalse(SupportLightPulse.isOn(percent: 63))
        XCTAssertTrue(SupportLightPulse.isOn(percent: 64))
        XCTAssertFalse(SupportLightPulse.isOn(percent: 99))
        XCTAssertTrue(SupportLightPulse.isOn(percent: 100))
    }
}
