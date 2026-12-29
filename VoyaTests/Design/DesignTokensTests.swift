import XCTest
@testable import Voya

final class DesignTokensTests: XCTestCase {
    func testSpacingScale() {
        XCTAssertEqual(Spacing.xs, 4)
        XCTAssertEqual(Spacing.sm, 8)
        XCTAssertEqual(Spacing.md, 12)
        XCTAssertEqual(Spacing.lg, 16)
        XCTAssertEqual(Spacing.xl, 20)
        XCTAssertEqual(Spacing.xxl, 24)
    }

    func testSpacingScaleIsStrictlyIncreasing() {
        XCTAssertLessThan(Spacing.xs, Spacing.sm)
        XCTAssertLessThan(Spacing.sm, Spacing.md)
        XCTAssertLessThan(Spacing.md, Spacing.lg)
        XCTAssertLessThan(Spacing.lg, Spacing.xl)
        XCTAssertLessThan(Spacing.xl, Spacing.xxl)
    }

    func testRadius() {
        XCTAssertEqual(Radius.tile, 14)
        XCTAssertEqual(Radius.card, 16)
        XCTAssertEqual(Radius.sheet, 24)
    }

    func testRadiusScaleIsStrictlyIncreasing() {
        XCTAssertLessThan(Radius.tile, Radius.card)
        XCTAssertLessThan(Radius.card, Radius.sheet)
    }

    func testOpacity() {
        XCTAssertEqual(Opacity.selectedFill, 0.12)
        XCTAssertEqual(Opacity.halo, 0.25)
        XCTAssertEqual(Opacity.scrim, 0.5)
    }

    func testOpacityValuesStayWithinUnitRange() {
        XCTAssertGreaterThanOrEqual(Opacity.selectedFill, 0)
        XCTAssertLessThanOrEqual(Opacity.selectedFill, 1)
        XCTAssertGreaterThanOrEqual(Opacity.halo, 0)
        XCTAssertLessThanOrEqual(Opacity.halo, 1)
        XCTAssertGreaterThanOrEqual(Opacity.scrim, 0)
        XCTAssertLessThanOrEqual(Opacity.scrim, 1)
    }

    func testFlatButtonSizeHeights() {
        XCTAssertEqual(FlatButtonSize.compact.rawValue, 48)
        XCTAssertEqual(FlatButtonSize.regular.rawValue, 56)
        XCTAssertEqual(FlatButtonSize.large.rawValue, 80)
    }

    func testFlatButtonSizeScaleIsStrictlyIncreasing() {
        XCTAssertLessThan(FlatButtonSize.compact.rawValue, FlatButtonSize.regular.rawValue)
        XCTAssertLessThan(FlatButtonSize.regular.rawValue, FlatButtonSize.large.rawValue)
    }

    func testFlatButtonStyleDefaultsToPrimaryRegular() {
        XCTAssertEqual(FlatButtonStyle().kind, .primary)
        XCTAssertEqual(FlatButtonStyle().size, .regular)
    }

    func testFlatHelperDefaultsToPrimaryRegular() {
        XCTAssertEqual(FlatButtonStyle.flat().kind, .primary)
        XCTAssertEqual(FlatButtonStyle.flat().size, .regular)
        XCTAssertEqual(FlatButtonStyle.flat(.alert, size: .large).kind, .alert)
        XCTAssertEqual(FlatButtonStyle.flat(.alert, size: .large).size, .large)
    }

    func testMotionCameraAndSeatbeltPulseTokensAreDistinct() {
        XCTAssertNotEqual(String(describing: Motion.camera), String(describing: Motion.seatbeltPulse))
    }
}
