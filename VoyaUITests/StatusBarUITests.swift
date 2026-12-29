import XCTest
import CoreGraphics

final class StatusBarUITests: VoyaUITestCase {
    func testStatusBarIsVisibleOnMap() {
        launch(dark: true)
        waitForState(element("loading.screen"), predicate: "exists == false", timeout: 20)
        wait(destinationField)
        XCTAssertGreaterThan(brightStatusBarPixelCount(), 20)
    }

    func testStatusBarIsVisibleOnHistoryTab() {
        launch(dark: true)
        waitForState(element("loading.screen"), predicate: "exists == false", timeout: 20)
        wait(destinationField)
        wait(app.tabBars.buttons["Histórico"]).tap()
        XCTAssertGreaterThan(brightStatusBarPixelCount(), 20)
    }

    func testStatusBarIsHiddenDuringSplash() {
        launch(dark: true, extraArguments: ["-show-splash"])
        wait(element("splash.screen"), timeout: 5)
        XCTAssertLessThan(brightStatusBarPixelCount(), 20)
        waitForState(element("splash.screen"), predicate: "exists == false", timeout: 20)
        waitForState(element("loading.screen"), predicate: "exists == false", timeout: 20)
        wait(destinationField)
        let deadline = Date().addingTimeInterval(5)
        while brightStatusBarPixelCount() <= 20 && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.25)
        }
        XCTAssertGreaterThan(brightStatusBarPixelCount(), 20)
    }

    private func brightStatusBarPixelCount() -> Int {
        guard let image = XCUIScreen.main.screenshot().image.cgImage else { return 0 }
        let bytesPerPixel = 4
        let bytesPerRow = image.width * bytesPerPixel
        var pixels = [UInt8](repeating: 0, count: image.height * bytesPerRow)
        let drawn = pixels.withUnsafeMutableBytes { storage -> Bool in
            guard let context = CGContext(
                data: storage.baseAddress,
                width: image.width,
                height: image.height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                return false
            }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return true
        }
        guard drawn else { return 0 }
        let sampleHeight = image.height / 18
        let leftEdge = image.width * 2 / 5
        let rightEdge = image.width * 3 / 5
        var count = 0
        for y in 0..<sampleHeight {
            for x in 0..<image.width where x < leftEdge || x > rightEdge {
                let offset = y * bytesPerRow + x * bytesPerPixel
                if pixels[offset] > 180 && pixels[offset + 1] > 180 && pixels[offset + 2] > 180 {
                    count += 1
                }
            }
        }
        return count
    }
}
