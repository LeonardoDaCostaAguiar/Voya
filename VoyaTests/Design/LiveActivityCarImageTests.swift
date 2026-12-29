import XCTest

final class LiveActivityCarImageTests: XCTestCase {
    func test_smallName_mapsComfortSpriteToSmallAsset() {
        XCTAssertEqual(LiveActivityCarImage.smallName(for: "TopCarComfort"), "TopCarComfortSmall")
    }

    func test_smallName_mapsAuroraSpriteToSmallAsset() {
        XCTAssertEqual(LiveActivityCarImage.smallName(for: "TopCarAurora"), "TopCarAuroraSmall")
    }

    func test_smallName_returnsUnknownSpriteUnchanged() {
        XCTAssertEqual(LiveActivityCarImage.smallName(for: "TopCarFuture"), "TopCarFuture")
    }
}
