import XCTest
@testable import Voya

final class SlideToStartTests: XCTestCase {
    func testTrackGeometry() {
        XCTAssertEqual(SlideToStart.trackHeight, 56)
        XCTAssertEqual(SlideToStart.thumbSize, 52)
        XCTAssertEqual(SlideToStart.thumbInset, 2)
    }

    func testAvailableTravelIsWidthMinusFiftySix() {
        XCTAssertEqual(SlideToStart.availableTravel(for: 335), 279)
        XCTAssertEqual(SlideToStart.availableTravel(for: 56), 0)
        XCTAssertEqual(SlideToStart.availableTravel(for: 0), 0)
        XCTAssertEqual(SlideToStart.availableTravel(for: -10), 0)
    }

    func testShouldActivateAtSeventyPercent() {
        let available = SlideToStart.availableTravel(for: 335)
        XCTAssertEqual(available, 279)
        XCTAssertFalse(SlideToStart.shouldActivate(translation: 0, available: available))
        XCTAssertFalse(SlideToStart.shouldActivate(translation: 195, available: available))
        XCTAssertTrue(SlideToStart.shouldActivate(translation: 196, available: available))
        XCTAssertTrue(SlideToStart.shouldActivate(translation: available, available: available))
        XCTAssertFalse(SlideToStart.shouldActivate(translation: available, available: 0))
    }

    func testLabelOpacityFadesWithThumb() {
        let available = SlideToStart.availableTravel(for: 335)
        XCTAssertEqual(SlideToStart.labelOpacity(offset: 0, available: available), 1, accuracy: 0.001)
        XCTAssertEqual(SlideToStart.labelOpacity(offset: available / 2, available: available), 0.5, accuracy: 0.001)
        XCTAssertEqual(SlideToStart.labelOpacity(offset: available, available: available), 0, accuracy: 0.001)
        XCTAssertEqual(SlideToStart.labelOpacity(offset: 100, available: 0), 1, accuracy: 0.001)
    }

    func testQuoteStateWithoutQuoteWhileLoading() {
        XCTAssertEqual(RidePanel.quoteState(quote: nil, isLoading: true), .quoting)
    }

    func testQuoteStateWithoutQuoteAfterFailure() {
        XCTAssertEqual(RidePanel.quoteState(quote: nil, isLoading: false), .failed)
    }

    func testQuoteStateWithQuote() {
        let quote = RideQuote(
            destination: Place(id: "dest", title: "Destino", address: "Rua Teste, 100", coordinate: Coordinate(latitude: -22.9, longitude: -47.06)),
            route: RoutePath(points: [], distanceMeters: 5000, durationSeconds: 600),
            baseFare: 12.5,
            discountPercent: 0
        )
        XCTAssertEqual(RidePanel.quoteState(quote: quote, isLoading: false), .ready)
        XCTAssertEqual(RidePanel.quoteState(quote: quote, isLoading: true), .ready)
    }

    func testAdaptivePanelHeightReservesMapSpace() {
        XCTAssertEqual(RidePanel.panelReservedMapHeight, 240)
        XCTAssertEqual(RidePanel.adaptiveMaxContentHeight(screenHeight: 667), 427)
        XCTAssertEqual(RidePanel.adaptiveMaxContentHeight(screenHeight: 932), 520)
        XCTAssertEqual(RidePanel.adaptiveMaxContentHeight(screenHeight: 800), 520)
        XCTAssertEqual(RidePanel.adaptiveMaxContentHeight(screenHeight: 400), 160)
        XCTAssertEqual(RidePanel.adaptiveMaxContentHeight(screenHeight: 200), 0)
    }

    func testFeedbackSkipKey() {
        XCTAssertEqual(L10n.feedbackSkip.rawValue, "feedback.skip")
    }

    func testErrorRetryKey() {
        XCTAssertEqual(L10n.errorRetry.rawValue, "error.retry")
    }

    func testQuoteLoadingKey() {
        XCTAssertEqual(L10n.quoteLoading.rawValue, "quote.loading")
    }
}
