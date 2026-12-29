import XCTest
@testable import Voya

@MainActor
final class VoyaCenterViewModelTests: XCTestCase {
    func testSlideToStartRequiresMostOfTheTrack() {
        XCTAssertFalse(SlideToStart.shouldActivate(translation: 69, available: 100))
        XCTAssertTrue(SlideToStart.shouldActivate(translation: 70, available: 100))
        XCTAssertFalse(SlideToStart.shouldActivate(translation: 100, available: 0))
    }

    func testMusicWaveformMovesAndRespectsReduceMotion() {
        let initial = MusicWaveform.level(index: 3, time: 0, reduceMotion: false)
        let later = MusicWaveform.level(index: 3, time: 0.5, reduceMotion: false)
        XCTAssertNotEqual(initial, later)
        XCTAssertEqual(
            MusicWaveform.level(index: 3, time: 0, reduceMotion: true),
            MusicWaveform.level(index: 3, time: 0.5, reduceMotion: true)
        )
        XCTAssertTrue((0.25...1).contains(initial))
        XCTAssertTrue((0.25...1).contains(later))
    }

    func testTemperatureStartsInsideTheAllowedRange() {
        let sut = VoyaCenterViewModel()
        XCTAssertEqual(VoyaCenterViewModel.temperatureRange, 17...25)
        XCTAssertTrue(VoyaCenterViewModel.temperatureRange.contains(sut.temperature))
    }

    func testTemperatureNeverGoesBelowSeventeen() {
        let sut = VoyaCenterViewModel()
        for _ in 0..<30 { sut.decreaseTemperature() }
        XCTAssertEqual(sut.temperature, 17)
        XCTAssertFalse(sut.canDecreaseTemperature)
        XCTAssertTrue(sut.canIncreaseTemperature)
    }

    func testTemperatureNeverGoesAboveTwentyFive() {
        let sut = VoyaCenterViewModel()
        for _ in 0..<30 { sut.increaseTemperature() }
        XCTAssertEqual(sut.temperature, 25)
        XCTAssertFalse(sut.canIncreaseTemperature)
        XCTAssertTrue(sut.canDecreaseTemperature)
    }

    func testTemperatureMovesOneDegreeAtATime() {
        let sut = VoyaCenterViewModel()
        let start = sut.temperature
        sut.increaseTemperature()
        XCTAssertEqual(sut.temperature, start + 1)
        sut.decreaseTemperature()
        sut.decreaseTemperature()
        XCTAssertEqual(sut.temperature, start - 1)
    }

    func testPlaylistSyncUsesTheSelectedService() {
        let sut = VoyaCenterViewModel()
        XCTAssertNil(sut.syncedService)
        XCTAssertEqual(sut.selectedService, .appleMusic)
        sut.syncPlaylist()
        XCTAssertEqual(sut.syncedService, .appleMusic)
        sut.selectedService = .spotify
        XCTAssertEqual(sut.syncedService, .appleMusic)
        sut.syncPlaylist()
        XCTAssertEqual(sut.syncedService, .spotify)
    }

    func testResetRestoresDefaults() {
        let sut = VoyaCenterViewModel()
        sut.increaseTemperature()
        sut.selectedService = .spotify
        sut.syncPlaylist()
        sut.reset()
        XCTAssertEqual(sut.temperature, VoyaCenterViewModel.defaultTemperature)
        XCTAssertEqual(sut.selectedService, .appleMusic)
        XCTAssertNil(sut.syncedService)
    }

    func testTemperatureIsShownInFahrenheitWhenImperial() {
        XCTAssertEqual(Formatters.temperature(Double(VoyaCenterViewModel.temperatureRange.lowerBound), units: .imperial), "63\u{00B0}F")
        XCTAssertEqual(Formatters.temperature(Double(VoyaCenterViewModel.temperatureRange.upperBound), units: .imperial), "77\u{00B0}F")
    }
}
