import XCTest
@testable import Voya

@MainActor
final class AutocompleteFieldViewModelTests: XCTestCase {
    private let suggestion = PlaceSuggestion(id: "1", primaryText: "Parque", secondaryText: "SP")
    private let place = Place(id: "1", title: "Parque", address: "Rua A", coordinate: Coordinate(latitude: -23.5, longitude: -46.6))

    private func makeSUT(_ places: MockPlaces, debounce: UInt64 = 0) -> AutocompleteFieldViewModel {
        let sut = AutocompleteFieldViewModel(places: places, languageCode: "es", debounceNanoseconds: debounce)
        sut.nearby = { Coordinate(latitude: -23.5, longitude: -46.6) }
        return sut
    }

    func testFirstCharacterNeverSearches() async {
        let places = MockPlaces()
        places.suggestionsResult = .failure(VoyaError.network)
        let sut = makeSUT(places)
        sut.text = "P"
        await sut.searchTask?.value
        XCTAssertEqual(places.suggestionCalls, 0)
        XCTAssertNil(sut.errorKey)
        XCTAssertFalse(sut.isSearching)
        XCTAssertTrue(sut.hasUserEdits)
    }

    func testTypingPublishesSuggestionsWithLanguageAndNearby() async {
        let places = MockPlaces()
        places.suggestionsResult = .success([suggestion])
        let sut = makeSUT(places)
        sut.text = "Par"
        await sut.searchTask?.value
        XCTAssertEqual(sut.suggestions, [suggestion])
        XCTAssertTrue(sut.hasSearched)
        XCTAssertTrue(sut.showsResults)
        XCTAssertEqual(places.lastQuery, "Par")
        XCTAssertEqual(places.lastLanguage, "es")
        XCTAssertEqual(places.lastNearby, Coordinate(latitude: -23.5, longitude: -46.6))
    }

    func testQueryIsTrimmed() async {
        let places = MockPlaces()
        let sut = makeSUT(places)
        sut.text = "  par  "
        await sut.searchTask?.value
        XCTAssertEqual(places.lastQuery, "par")
    }

    func testProgrammaticTextDoesNotSearchAndResetsEdits() async {
        let places = MockPlaces()
        let sut = makeSUT(places)
        sut.text = "Pa"
        await sut.searchTask?.value
        sut.setText("Av. Paulista, 1000")
        await sut.searchTask?.value
        XCTAssertEqual(places.suggestionCalls, 1)
        XCTAssertEqual(sut.text, "Av. Paulista, 1000")
        XCTAssertFalse(sut.hasUserEdits)
        XCTAssertTrue(sut.suggestions.isEmpty)
        XCTAssertFalse(sut.showsResults)
    }

    func testNoResultsMarksSearched() async {
        let sut = makeSUT(MockPlaces())
        sut.text = "zzz"
        await sut.searchTask?.value
        XCTAssertTrue(sut.hasSearched)
        XCTAssertTrue(sut.suggestions.isEmpty)
        XCTAssertTrue(sut.showsResults)
    }

    func testErrorIsReportedAndClearedOnNextKey() async {
        let places = MockPlaces()
        places.suggestionsResult = .failure(VoyaError.network)
        let sut = makeSUT(places)
        sut.text = "Pa"
        await sut.searchTask?.value
        XCTAssertEqual(sut.errorKey, .errorNetwork)
        XCTAssertTrue(sut.showsResults)
        places.suggestionsResult = .success([suggestion])
        sut.text = "Par"
        XCTAssertNil(sut.errorKey)
        await sut.searchTask?.value
        XCTAssertEqual(sut.suggestions, [suggestion])
    }

    func testDebounceKeepsOnlyLastQuery() async {
        let places = MockPlaces()
        let sut = makeSUT(places, debounce: 60_000_000)
        sut.text = "pa"
        sut.text = "par"
        sut.text = "parq"
        await sut.searchTask?.value
        try? await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertEqual(places.suggestionCalls, 1)
        XCTAssertEqual(places.lastQuery, "parq")
    }

    func testShortTextClearsSuggestions() async {
        let places = MockPlaces()
        places.suggestionsResult = .success([suggestion])
        let sut = makeSUT(places)
        sut.text = "par"
        await sut.searchTask?.value
        sut.text = "p"
        XCTAssertTrue(sut.suggestions.isEmpty)
        XCTAssertFalse(sut.hasSearched)
    }

    func testDuplicateSuggestionsAreRemoved() async {
        let places = MockPlaces()
        places.suggestionsResult = .success([suggestion, suggestion])
        let sut = makeSUT(places)
        sut.text = "par"
        await sut.searchTask?.value
        XCTAssertEqual(sut.suggestions.count, 1)
    }

    func testSelectFillsTextAndNotifies() async {
        let places = MockPlaces()
        places.suggestionsResult = .success([suggestion])
        places.placeResult = .success(place)
        let sut = makeSUT(places)
        var selected: Place?
        sut.onSelect = { selected = $0 }
        sut.text = "par"
        await sut.searchTask?.value
        await sut.select(suggestion)
        XCTAssertEqual(selected, place)
        XCTAssertEqual(sut.text, "Parque")
        XCTAssertTrue(sut.suggestions.isEmpty)
        XCTAssertFalse(sut.isSearching)
        XCTAssertFalse(sut.hasUserEdits)
    }

    func testSelectFailureSetsError() async {
        let places = MockPlaces()
        places.placeResult = .failure(VoyaError.noResults)
        let sut = makeSUT(places)
        var selected: Place?
        sut.onSelect = { selected = $0 }
        await sut.select(suggestion)
        XCTAssertNil(selected)
        XCTAssertEqual(sut.errorKey, .errorNoResults)
    }

    func testSubmitSelectsFirstSuggestion() async {
        let places = MockPlaces()
        places.suggestionsResult = .success([suggestion])
        places.placeResult = .success(place)
        let sut = makeSUT(places)
        var selected: Place?
        sut.onSelect = { selected = $0 }
        sut.text = "par"
        await sut.searchTask?.value
        await sut.submit()
        XCTAssertEqual(selected, place)
    }

    func testSubmitWithoutSuggestionsDoesNothing() async {
        let sut = makeSUT(MockPlaces())
        var called = false
        sut.onSelect = { _ in called = true }
        await sut.submit()
        XCTAssertFalse(called)
    }

    func testDismissSuggestionsKeepsText() async {
        let places = MockPlaces()
        places.suggestionsResult = .success([suggestion])
        let sut = makeSUT(places)
        sut.text = "par"
        await sut.searchTask?.value
        sut.dismissSuggestions()
        XCTAssertTrue(sut.suggestions.isEmpty)
        XCTAssertEqual(sut.text, "par")
    }
}
