import XCTest
@testable import Voya

@MainActor
final class AutocompleteFieldSubmitTests: XCTestCase {
    private let suggestion = PlaceSuggestion(id: "1", primaryText: "Parque", secondaryText: "SP")
    private let place = Place(id: "1", title: "Parque", address: "Rua A", coordinate: Coordinate(latitude: -23.5, longitude: -46.6))

    private func makeSUT(_ places: MockPlaces) -> AutocompleteFieldViewModel {
        let sut = AutocompleteFieldViewModel(places: places, languageCode: "pt", debounceNanoseconds: 0)
        sut.nearby = { Coordinate(latitude: -23.5, longitude: -46.6) }
        return sut
    }

    func testSubmitWithoutSuggestionsSearchesAndShowsEmptyState() async {
        let places = MockPlaces()
        places.suggestionsResult = .success([])
        let sut = makeSUT(places)
        sut.setText("zzz")
        XCTAssertEqual(places.suggestionCalls, 0)
        let didSelect = await sut.submit()
        XCTAssertFalse(didSelect)
        XCTAssertEqual(places.suggestionCalls, 1)
        XCTAssertEqual(places.lastQuery, "zzz")
        XCTAssertTrue(sut.hasSearched)
        XCTAssertTrue(sut.suggestions.isEmpty)
        XCTAssertTrue(sut.showsResults)
    }

    func testSubmitWithoutSuggestionsSurfacesSearchError() async {
        let places = MockPlaces()
        places.suggestionsResult = .failure(VoyaError.network)
        let sut = makeSUT(places)
        sut.setText("Par")
        let didSelect = await sut.submit()
        XCTAssertFalse(didSelect)
        XCTAssertEqual(places.suggestionCalls, 1)
        XCTAssertEqual(sut.errorKey, .errorNetwork)
        XCTAssertTrue(sut.showsResults)
    }

    func testSubmitWithShortTextDoesNotSearch() async {
        let places = MockPlaces()
        let sut = makeSUT(places)
        sut.setText("P")
        let didSelect = await sut.submit()
        XCTAssertFalse(didSelect)
        XCTAssertEqual(places.suggestionCalls, 0)
        XCTAssertFalse(sut.hasSearched)
        XCTAssertFalse(sut.showsResults)
    }

    func testSubmitReturnsTrueWhenSelectingFirstSuggestion() async {
        let places = MockPlaces()
        places.suggestionsResult = .success([suggestion])
        places.placeResult = .success(place)
        let sut = makeSUT(places)
        var selected: Place?
        sut.onSelect = { selected = $0 }
        sut.text = "par"
        await sut.searchTask?.value
        let didSelect = await sut.submit()
        XCTAssertTrue(didSelect)
        XCTAssertEqual(selected, place)
    }

    func testSubmitTrimsQueryBeforeSearching() async {
        let places = MockPlaces()
        places.suggestionsResult = .success([])
        let sut = makeSUT(places)
        sut.setText("  zzz  ")
        let didSelect = await sut.submit()
        XCTAssertFalse(didSelect)
        XCTAssertEqual(places.lastQuery, "zzz")
    }
}
