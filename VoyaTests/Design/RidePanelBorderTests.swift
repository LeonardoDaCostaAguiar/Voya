import XCTest
import SwiftUI
@testable import Voya

@MainActor
final class RidePanelBorderTests: XCTestCase {
    func testFlatCardKeepsBorderByDefault() {
        XCTAssertTrue(FlatCard(cornerRadius: Radius.card).showsBorder)
    }

    func testFlatCardWithoutBorder() {
        XCTAssertFalse(FlatCard(cornerRadius: Radius.card, showsBorder: false).showsBorder)
    }

    func testFlatTileKeepsBorderByDefault() {
        XCTAssertTrue(FlatTile(cornerRadius: Radius.tile).showsBorder)
    }

    func testFlatTileWithoutBorder() {
        XCTAssertFalse(FlatTile(cornerRadius: Radius.tile, showsBorder: false).showsBorder)
    }

    func testSelectableRowCardKeepsUnselectedBorderByDefault() {
        let card = SelectableRowCard(isSelected: false, selectedTint: Palette.accent.color) {
            Text("Voya Aurora")
        }
        XCTAssertTrue(card.showsUnselectedBorder)
    }

    func testSelectableRowCardWithoutUnselectedBorder() {
        let card = SelectableRowCard(isSelected: false, selectedTint: Palette.accent.color, showsUnselectedBorder: false) {
            Text("Voya Aurora")
        }
        XCTAssertFalse(card.showsUnselectedBorder)
    }

    func testSelectableRowCardKeepsSelectionWhileUnselectedBorderIsHidden() {
        let card = SelectableRowCard(isSelected: true, selectedTint: Palette.accent.color, showsUnselectedBorder: false) {
            Text("Voya Aurora")
        }
        XCTAssertTrue(card.isSelected)
        XCTAssertFalse(card.showsUnselectedBorder)
    }

    func testFlatButtonStyleKeepsBorderByDefault() {
        XCTAssertTrue(FlatButtonStyle().showsBorder)
        XCTAssertTrue(FlatButtonStyle.flat(.secondary).showsBorder)
    }

    func testFlatButtonStyleWithoutBorder() {
        XCTAssertFalse(FlatButtonStyle(kind: .secondary, showsBorder: false).showsBorder)
        XCTAssertFalse(FlatButtonStyle.flat(.secondary, showsBorder: false).showsBorder)
    }

    func testFlatHelperPreservesKindAndSizeWhenRemovingBorder() {
        let style = FlatButtonStyle.flat(.secondary, size: .large, showsBorder: false)
        XCTAssertEqual(style.kind, .secondary)
        XCTAssertEqual(style.size, .large)
        XCTAssertFalse(style.showsBorder)
    }

    func testStatTileKeepsBorderByDefault() {
        let tile = StatTile(title: .rideDistance, value: "1,2 km", identifier: "ride.quote.distance")
        XCTAssertTrue(tile.showsBorder)
    }

    func testStatTileWithoutBorder() {
        let tile = StatTile(title: .rideDistance, value: "1,2 km", identifier: "ride.quote.distance", showsBorder: false)
        XCTAssertFalse(tile.showsBorder)
    }

    func testStatTileAnimatesValueChangeByDefault() {
        let tile = StatTile(title: .rideDistance, value: "1,2 km", identifier: "ride.quote.distance")
        XCTAssertTrue(tile.animatesValueChange)
    }

    func testStatTileWithoutValueAnimation() {
        let tile = StatTile(title: .rideDistance, value: "1,2 km", identifier: "ride.quote.distance", animatesValueChange: false)
        XCTAssertFalse(tile.animatesValueChange)
    }

    func testArrivalTileKeepsBorderByDefault() throws {
        let viewModel = try AppEnvironment.stubbed().makeRideViewModel()
        let tile = ArrivalTile(viewModel: viewModel, identifier: "ride.arrival")
        XCTAssertTrue(tile.showsBorder)
    }

    func testArrivalTileWithoutBorder() throws {
        let viewModel = try AppEnvironment.stubbed().makeRideViewModel()
        let tile = ArrivalTile(viewModel: viewModel, identifier: "ride.arrival", showsBorder: false)
        XCTAssertFalse(tile.showsBorder)
    }
}
