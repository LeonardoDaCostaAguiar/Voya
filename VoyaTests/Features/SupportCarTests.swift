import XCTest
@testable import Voya

final class SupportCarTests: XCTestCase {
    func testRecenterKeyRemoved() {
        XCTAssertNil(L10n(rawValue: "map.recenter"))
    }

    func testSupportCarKey() {
        XCTAssertEqual(L10n.emergencySupportCar.rawValue, "emergency.support_car")
    }

    func testRescueVehicleAccessibilityID() {
        XCTAssertEqual(AccessibilityID.rescueVehicle, "map.rescue.vehicle")
    }

    func testMapCarAnnotationDefaultsToNormalCar() {
        let annotation = MapCarAnnotation(length: 28)
        XCTAssertFalse(annotation.isRescue)
    }

    func testMapCarAnnotationKeepsRescueFlag() {
        let annotation = MapCarAnnotation(length: 28, isRescue: true)
        XCTAssertTrue(annotation.isRescue)
    }

    func testTopDownCarViewDefaultsToNormalCar() {
        let car = TopDownCarView(length: 28)
        XCTAssertFalse(car.isRescue)
    }

    func testTopDownCarViewKeepsRescueFlag() {
        let car = TopDownCarView(length: 28, isRescue: true)
        XCTAssertTrue(car.isRescue)
    }

    func testRegressionRoofLightBlinkIsDrivenByClockNotViewLifetime() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let quarter = Date(timeIntervalSinceReferenceDate: SupportRoofLightBlink.period / 4)
        let half = Date(timeIntervalSinceReferenceDate: SupportRoofLightBlink.period / 2)
        let threeQuarter = Date(timeIntervalSinceReferenceDate: SupportRoofLightBlink.period * 3 / 4)
        XCTAssertEqual(SupportRoofLightBlink.opacity(at: start, reduceMotion: false), SupportRoofLightBlink.litOpacity, accuracy: 0.001)
        XCTAssertEqual(SupportRoofLightBlink.opacity(at: quarter, reduceMotion: false), SupportRoofLightBlink.litOpacity, accuracy: 0.001)
        XCTAssertEqual(SupportRoofLightBlink.opacity(at: half, reduceMotion: false), SupportRoofLightBlink.litOpacity, accuracy: 0.001)
        XCTAssertEqual(SupportRoofLightBlink.opacity(at: threeQuarter, reduceMotion: false), SupportRoofLightBlink.darkOpacity, accuracy: 0.001)
        XCTAssertLessThan(SupportRoofLightBlink.darkOpacity, 0.2)
        XCTAssertEqual(
            SupportRoofLightBlink.opacity(at: quarter, reduceMotion: false),
            SupportRoofLightBlink.opacity(at: quarter.addingTimeInterval(SupportRoofLightBlink.period * 10), reduceMotion: false),
            accuracy: 0.001
        )
    }

    func testRegressionRoofLightIsBigEnoughToSeeOnTheMap() {
        XCTAssertGreaterThanOrEqual(SupportRoofLightBlink.lightHeight(length: 40), 4)
        XCTAssertGreaterThan(SupportRoofLightBlink.lightWidth(length: 60), 18)
        XCTAssertGreaterThan(SupportRoofLightBlink.lightHeight(length: 90), SupportRoofLightBlink.lightHeight(length: 40))
    }

    func testRoofLightStaysLitWithReduceMotion() {
        for offset in [0.0, 0.19, 0.38, 0.57] {
            let date = Date(timeIntervalSinceReferenceDate: offset)
            XCTAssertEqual(SupportRoofLightBlink.opacity(at: date, reduceMotion: true), 1, accuracy: 0.001)
        }
    }
}
