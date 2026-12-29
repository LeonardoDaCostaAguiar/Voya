import XCTest
import AVFoundation
import SwiftUI
import UIKit
@testable import Voya

final class SplashTests: XCTestCase {
    func testSplashEnabledByDefault() {
        XCTAssertTrue(SplashConfiguration.isEnabled(arguments: [], environment: [:]))
    }

    func testSplashDisabledWhileUITesting() {
        XCTAssertFalse(SplashConfiguration.isEnabled(arguments: ["-uitesting"], environment: [:]))
    }

    func testSplashDisabledWhileUnitTesting() {
        XCTAssertFalse(SplashConfiguration.isEnabled(arguments: [], environment: ["XCTestConfigurationFilePath": "/tmp/x"]))
    }

    func testShowArgumentForcesSplash() {
        XCTAssertTrue(SplashConfiguration.isEnabled(arguments: ["-uitesting", "-show-splash"], environment: ["XCTestConfigurationFilePath": "/tmp/x"]))
    }

    func testFallbackAndSafetyTimeoutsAreReasonable() {
        XCTAssertGreaterThanOrEqual(SplashConfiguration.fallbackSeconds, 1)
        XCTAssertLessThanOrEqual(SplashConfiguration.fallbackSeconds, 4)
        XCTAssertGreaterThan(SplashConfiguration.maxVideoSeconds, SplashConfiguration.fallbackSeconds)
    }

    func testWatchdogOutlivesTheVideoSafetyTimeout() {
        XCTAssertGreaterThan(SplashConfiguration.watchdogSeconds, SplashConfiguration.maxVideoSeconds)
        XCTAssertLessThanOrEqual(SplashConfiguration.watchdogSeconds, SplashConfiguration.maxVideoSeconds + 1)
    }

    func testVideoIsBundledAndPlayable() async throws {
        let url = try XCTUnwrap(SplashConfiguration.videoURL)
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        XCTAssertGreaterThan(duration, 2)
        XCTAssertLessThan(duration, SplashConfiguration.maxVideoSeconds)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        XCTAssertFalse(tracks.isEmpty)
        let size = try await XCTUnwrap(tracks.first).load(.naturalSize)
        XCTAssertGreaterThan(size.height, size.width)
        let playable = try await asset.load(.isPlayable)
        XCTAssertTrue(playable)
    }

    func testVideoHasNoAudioTrack() async throws {
        let url = try XCTUnwrap(SplashConfiguration.videoURL)
        let audio = try await AVURLAsset(url: url).loadTracks(withMediaType: .audio)
        XCTAssertTrue(audio.isEmpty)
    }

    func testOverlayAndLogoAreFortyPercentTransparent() {
        XCTAssertEqual(SplashStyle.transparency, 0.4, accuracy: 0.0001)
        XCTAssertEqual(SplashStyle.overlayOpacity, 0.6, accuracy: 0.0001)
        XCTAssertEqual(SplashStyle.logoOpacity, 0.6, accuracy: 0.0001)
    }

    private func hex(of color: Color) -> Int {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return (Int((red * 255).rounded()) << 16) | (Int((green * 255).rounded()) << 8) | Int((blue * 255).rounded())
    }

    func testOverlayKeepsTheFrozenSplashColors() {
        XCTAssertEqual(hex(of: SplashStyle.backgroundTop), 0x0A1219)
        XCTAssertEqual(hex(of: SplashStyle.overlayTop), 0x0A1219)
        XCTAssertEqual(hex(of: SplashStyle.overlayBottom), 0x2F5D8A)
    }

    func testCoordinatorFinishesOnlyOnce() {
        var finished = 0
        let coordinator = SplashVideoCoordinator(onFinish: { finished += 1 })
        XCTAssertFalse(coordinator.isFinished)
        coordinator.finish()
        coordinator.finish()
        XCTAssertTrue(coordinator.isFinished)
        XCTAssertEqual(finished, 1)
    }

    func testCoordinatorFinishesByItselfWhenThereIsNoVideo() {
        let expectation = expectation(description: "finished")
        let coordinator = SplashVideoCoordinator(fallbackDelay: 0.05, onFinish: { expectation.fulfill() })
        coordinator.start(url: nil, layer: nil)
        wait(for: [expectation], timeout: 2)
        XCTAssertTrue(coordinator.isFinished)
    }

    func testCoordinatorFinishesWhenTheVideoEnds() throws {
        let url = try XCTUnwrap(SplashConfiguration.videoURL)
        let expectation = expectation(description: "finished")
        let coordinator = SplashVideoCoordinator(maxDuration: 12, onFinish: { expectation.fulfill() })
        coordinator.start(url: url, layer: nil)
        wait(for: [expectation], timeout: 20)
        XCTAssertTrue(coordinator.isFinished)
        coordinator.stop()
    }

    func testCoordinatorFinishesWhenTheVideoCannotBeLoaded() {
        let expectation = expectation(description: "finished")
        let coordinator = SplashVideoCoordinator(maxDuration: 60, onFinish: { expectation.fulfill() })
        coordinator.start(url: URL(fileURLWithPath: "/tmp/voya-missing-video.mp4"), layer: nil)
        wait(for: [expectation], timeout: 5)
        coordinator.stop()
    }

    func testLaunchBackgroundColorIsBundled() {
        XCTAssertNotNil(UIColor(named: "LaunchBackground", in: Bundle.main, compatibleWith: nil))
    }

    func testSplashPaletteMatchesBrand() {
        XCTAssertEqual(UIColor(SplashStyle.overlayBottom).cgColor.components?.count ?? 0 >= 3, true)
        XCTAssertEqual(Palette.accent.dark, 0x6F9AC8)
    }

    @MainActor
    func testLogoStylesScale() {
        XCTAssertLessThan(VoyaLogo.Style.navigation.height, VoyaLogo.Style.splash.height)
        XCTAssertEqual(
            VoyaLogo.Style.navigation.height,
            VoyaLogo.Style.navigationBaseHeight * VoyaLogo.Style.navigationScale,
            accuracy: 0.001
        )
        XCTAssertLessThanOrEqual(VoyaLogo.Style.navigation.height, VoyaLogo.Style.navigationMaximumHeight)
        XCTAssertNotNil(UIImage(named: "VoyaLogo", in: Bundle.main, compatibleWith: nil))
    }

    func testVoyaLogoReplacesMarkOnSplashAndLoading() {
        XCTAssertEqual(VoyaLogo.Style.splash.height, 76)
        XCTAssertLessThan(VoyaLogo.Style.navigation.height, VoyaLogo.Style.splash.height)
        XCTAssertEqual(AccessibilityID.logo, "brand.logo")
        XCTAssertNotNil(UIImage(named: "VoyaLogo", in: Bundle.main, compatibleWith: nil))
    }

}
