import Foundation

@MainActor
final class AutocompleteFieldViewModel: ObservableObject {
    @Published var text = "" {
        didSet {
            if !isProgrammatic, text != oldValue {
                userDidType()
            }
        }
    }
    @Published private(set) var suggestions: [PlaceSuggestion] = []
    @Published private(set) var isSearching = false
    @Published private(set) var hasSearched = false
    @Published private(set) var hasUserEdits = false
    @Published var errorKey: L10n?

    private(set) var searchTask: Task<Void, Never>?

    var nearby: () -> Coordinate? = { nil }
    var onSelect: ((Place) -> Void)?

    private let places: PlacesServicing
    private let languageCode: String
    private let debounceNanoseconds: UInt64
    private var isProgrammatic = false
    private var generation = 0

    init(places: PlacesServicing, languageCode: String, debounceNanoseconds: UInt64 = 250_000_000) {
        self.places = places
        self.languageCode = languageCode
        self.debounceNanoseconds = debounceNanoseconds
    }

    var showsResults: Bool {
        !suggestions.isEmpty || hasSearched || isSearching || errorKey != nil
    }

    func setText(_ value: String) {
        generation += 1
        searchTask?.cancel()
        isProgrammatic = true
        text = value
        isProgrammatic = false
        hasUserEdits = false
        resetResults()
        errorKey = nil
    }

    func dismissSuggestions() {
        generation += 1
        searchTask?.cancel()
        resetResults()
    }

    @discardableResult
    func select(_ suggestion: PlaceSuggestion) async -> Bool {
        generation += 1
        let current = generation
        searchTask?.cancel()
        isSearching = true
        defer {
            if generation == current {
                isSearching = false
            }
        }
        do {
            let place = try await places.place(for: suggestion, languageCode: languageCode)
            guard generation == current else { return false }
            setText(place.title)
            onSelect?(place)
            return true
        } catch is CancellationError {
            return false
        } catch {
            guard generation == current else { return false }
            errorKey = VoyaError.message(for: error)
            return false
        }
    }

    @discardableResult
    func submit() async -> Bool {
        if let first = suggestions.first {
            return await select(first)
        }
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else { return false }
        generation += 1
        searchTask?.cancel()
        await performSearch(query, generation: generation)
        return false
    }

    private func userDidType() {
        generation += 1
        let current = generation
        hasUserEdits = true
        searchTask?.cancel()
        errorKey = nil
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            resetResults()
            return
        }
        searchTask = Task { [weak self] in
            guard let self else { return }
            try? await Task.sleep(nanoseconds: self.debounceNanoseconds)
            guard !Task.isCancelled else { return }
            await self.performSearch(trimmed, generation: current)
        }
    }

    private func performSearch(_ query: String, generation current: Int) async {
        isSearching = true
        defer {
            if generation == current {
                isSearching = false
            }
        }
        do {
            let result = try await places.suggestions(for: query, near: nearby(), languageCode: languageCode)
            guard !Task.isCancelled, generation == current else { return }
            var seen = Set<String>()
            suggestions = result.filter { seen.insert($0.id).inserted }
            hasSearched = true
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled, generation == current else { return }
            suggestions = []
            hasSearched = false
            errorKey = VoyaError.message(for: error)
        }
    }

    private func resetResults() {
        suggestions = []
        hasSearched = false
        isSearching = false
    }
}
