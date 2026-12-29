import XCTest
import SwiftUI
import UIKit
@testable import Voya

@MainActor
final class PanelPolishTests: XCTestCase {
    func testReportProblemLabelWrapsToTwoLines() {
        XCTAssertEqual(RidePanel.reportProblemLabelLineLimit, 2)
    }

    func testReportProblemLabelLineLimitExceedsSingleLine() {
        XCTAssertGreaterThan(RidePanel.reportProblemLabelLineLimit, 1)
    }

    func testSecondaryButtonMinHeightFitsTwoLineLabel() {
        XCTAssertEqual(FlatButtonSize.regular.rawValue, 56)
        XCTAssertGreaterThanOrEqual(FlatButtonSize.regular.rawValue, 44)
    }

    func testRescueCarAlignsWithNormalCars() {
        XCTAssertEqual(PanelCarImage(imageName: "CarSideComfort", isRescue: true).imageName, "CarSideComfort")
        XCTAssertEqual(PanelCarImage(imageName: "CarSideAurora", isRescue: true).imageName, "CarSideAurora")
        XCTAssertEqual(PanelCarImage.rescueTintOpacity, 0.18)
    }

    func testRescueCarKeepsTintAndImageWhenShifted() {
        XCTAssertEqual(PanelCarImage.rescueTintOpacity, 0.18)
        XCTAssertEqual(PanelCarImage(imageName: "CarSideComfort", isRescue: true).imageName, "CarSideComfort")
    }

    func testReportProblemIconUsesPaletteCoral() {
        XCTAssertEqual(RidePanel.reportProblemIconTint, Palette.coral)
        XCTAssertEqual(RidePanel.reportProblemIconTint.light, 0xA85A4E)
        XCTAssertEqual(RidePanel.reportProblemIconTint.dark, 0xD98A7C)
    }

    func testReportProblemIconCoralResolvesInBothModes() {
        assertColor(RidePanel.reportProblemIconTint.resolved(for: .light), equals: 0xA85A4E)
        assertColor(RidePanel.reportProblemIconTint.resolved(for: .dark), equals: 0xD98A7C)
    }

    func testAlertButtonKindKeepsPaletteCoralTokens() {
        XCTAssertEqual(FlatButtonStyle.flat(.alert).kind, .alert)
        XCTAssertEqual(Palette.coral.light, 0xA85A4E)
        XCTAssertEqual(Palette.coral.dark, 0xD98A7C)
    }

    func testApproachTilesAnimateFasterThanSimulationTick() {
        XCTAssertEqual(SimulationConfig.standard.tickInterval, 0.25)
        XCTAssertEqual(RidePanel.approachValueAnimationDuration, 0.15)
        XCTAssertLessThan(RidePanel.approachValueAnimationDuration, SimulationConfig.standard.tickInterval)
    }

    func testStatTileKeepsDefaultAnimationDuration() {
        XCTAssertEqual(StatTile.defaultValueAnimationDuration, 0.2)
        XCTAssertLessThan(StatTile.defaultValueAnimationDuration, SimulationConfig.standard.tickInterval)
        let tile = StatTile(title: .rideDistance, value: "1,2 km", identifier: "ride.quote.distance")
        XCTAssertEqual(tile.valueAnimationDuration, 0.2)
        XCTAssertTrue(tile.animatesValueChange)
    }

    func testStatTileAcceptsShortValueAnimationDuration() {
        let tile = StatTile(
            title: .rideDistanceToYou,
            value: "120 m",
            identifier: "ride.approach.distance",
            showsBorder: false,
            valueAnimationDuration: RidePanel.approachValueAnimationDuration
        )
        XCTAssertTrue(tile.animatesValueChange)
        XCTAssertEqual(tile.valueAnimationDuration, 0.15)
        XCTAssertLessThan(tile.valueAnimationDuration, SimulationConfig.standard.tickInterval)
    }

    func testEtaTileKeepsNumericTransitionWithShortDuration() {
        let tile = StatTile(
            title: .rideArrivesIn,
            value: "3 min",
            identifier: "ride.approach.eta",
            showsBorder: false,
            valueAnimationDuration: RidePanel.approachValueAnimationDuration
        )
        XCTAssertTrue(tile.animatesValueChange)
        XCTAssertEqual(tile.valueAnimationDuration, 0.15)
        XCTAssertLessThan(tile.valueAnimationDuration, SimulationConfig.standard.tickInterval)
    }

    private func assertColor(_ color: UIColor, equals hex: UInt32, file: StaticString = #filePath, line: UInt = #line) {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        XCTAssertEqual(red * 255, CGFloat((hex >> 16) & 0xFF), accuracy: 0.6, file: file, line: line)
        XCTAssertEqual(green * 255, CGFloat((hex >> 8) & 0xFF), accuracy: 0.6, file: file, line: line)
        XCTAssertEqual(blue * 255, CGFloat(hex & 0xFF), accuracy: 0.6, file: file, line: line)
    }
}
