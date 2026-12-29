import Foundation
import MapKit

@MainActor
protocol PlacesServicing {
    func suggestions(for query: String, near: Coordinate?, languageCode: String) async throws -> [PlaceSuggestion]
    func place(for suggestion: PlaceSuggestion, languageCode: String) async throws -> Place
}

enum BrazilSearchScope {
    static let minimumLatitude = -33.75
    static let maximumLatitude = 5.27
    static let minimumLongitude = -73.99
    static let maximumLongitude = -34.79

    static var region: MKCoordinateRegion {
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: -14.24, longitude: -54.39),
            span: MKCoordinateSpan(latitudeDelta: 39.5, longitudeDelta: 40.0)
        )
    }

    static func contains(_ coordinate: Coordinate) -> Bool {
        (minimumLatitude...maximumLatitude).contains(coordinate.latitude)
            && (minimumLongitude...maximumLongitude).contains(coordinate.longitude)
    }

    static func accepts(countryCode: String?, coordinate: Coordinate) -> Bool {
        let code = countryCode?.trimmingCharacters(in: .whitespaces).uppercased() ?? ""
        if code == "BR" { return true }
        if !code.isEmpty { return false }
        return contains(coordinate)
    }

    static func searchRegion(near: Coordinate?) -> MKCoordinateRegion {
        guard let near, contains(near) else { return region }
        return MKCoordinateRegion(
            center: near.clCoordinate,
            latitudinalMeters: 60_000,
            longitudinalMeters: 60_000
        )
    }
}

@MainActor
final class MapKitPlacesService: NSObject, PlacesServicing, MKLocalSearchCompleterDelegate {
    private let completer = MKLocalSearchCompleter()
    private var continuation: CheckedContinuation<[MKLocalSearchCompletion], Error>?
    private var pendingID = 0
    private var pendingQuery: String?
    private var requestCounter = 0
    private var completions: [String: MKLocalSearchCompletion] = [:]
    private var completionOrder: [String] = []
    private var timeoutTask: Task<Void, Never>?
    static let maximumCachedCompletions = 60
    private var lastKey: String?
    private var lastResults: [MKLocalSearchCompletion] = []

    nonisolated static func cacheKey(query: String, near: Coordinate?) -> String {
        guard let near else { return query }
        let latitude = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), near.latitude)
        let longitude = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), near.longitude)
        return "\(query)|\(latitude),\(longitude)"
    }

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
    }

    nonisolated static func identifier(title: String, subtitle: String) -> String {
        "\(title)|\(subtitle)"
    }

    func suggestions(for query: String, near: Coordinate?, languageCode: String) async throws -> [PlaceSuggestion] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }
        let results: [MKLocalSearchCompletion]
        do {
            results = try await fetch(query: trimmed, near: near)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            let classified = VoyaError.classified(error)
            if classified == .noResults {
                return []
            }
            throw classified
        }
        var seen = Set<String>()
        var suggestions: [PlaceSuggestion] = []
        for completion in results {
            let id = Self.identifier(title: completion.title, subtitle: completion.subtitle)
            guard seen.insert(id).inserted else { continue }
            cache(completion, id: id)
            suggestions.append(
                PlaceSuggestion(id: id, primaryText: completion.title, secondaryText: completion.subtitle)
            )
        }
        return suggestions
    }

    private func cache(_ completion: MKLocalSearchCompletion, id: String) {
        if completions[id] == nil {
            completionOrder.append(id)
        }
        completions[id] = completion
        while completionOrder.count > Self.maximumCachedCompletions {
            let oldest = completionOrder.removeFirst()
            completions[oldest] = nil
        }
    }

    func place(for suggestion: PlaceSuggestion, languageCode: String) async throws -> Place {
        guard let completion = completions[suggestion.id] else {
            throw VoyaError.noResults
        }
        let response: MKLocalSearch.Response
        do {
            response = try await AsyncTimeout.run(nanoseconds: 10_000_000_000) {
                try await MKLocalSearch(request: MKLocalSearch.Request(completion: completion)).start()
            }
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw VoyaError.classified(error)
        }
        guard let item = response.mapItems.first(where: {
            BrazilSearchScope.accepts(
                countryCode: $0.placemark.isoCountryCode,
                coordinate: Coordinate($0.placemark.coordinate)
            )
        }) else {
            throw VoyaError.noResults
        }
        let placemark = item.placemark
        let address = AddressFormatter.string(for: placemark)
        return Place(
            id: suggestion.id,
            title: item.name ?? suggestion.primaryText,
            address: address.isEmpty ? suggestion.fullText : address,
            coordinate: Coordinate(placemark.coordinate)
        )
    }

    private func fetch(query: String, near: Coordinate?) async throws -> [MKLocalSearchCompletion] {
        let key = Self.cacheKey(query: query, near: near)
        if key == lastKey, continuation == nil {
            return lastResults
        }
        cancelPending(ifID: nil)
        requestCounter += 1
        let id = requestCounter
        pendingID = id
        completer.region = BrazilSearchScope.searchRegion(near: near)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                if Task.isCancelled {
                    continuation.resume(throwing: CancellationError())
                    return
                }
                self.continuation = continuation
                self.pendingQuery = query
                self.lastKey = key
                self.completer.queryFragment = query
                self.timeoutTask = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 10_000_000_000)
                    guard !Task.isCancelled else { return }
                    self.cancelPending(ifID: id, error: VoyaError.network)
                }
            }
        } onCancel: {
            Task { @MainActor in
                self.cancelPending(ifID: id)
            }
        }
    }

    private func cancelPending(ifID id: Int?, error: Error = CancellationError()) {
        guard let continuation else { return }
        if let id, id != pendingID { return }
        timeoutTask?.cancel()
        timeoutTask = nil
        continuation.resume(throwing: error)
        self.continuation = nil
        pendingQuery = nil
        lastKey = nil
    }

    private func finish(_ result: Result<[MKLocalSearchCompletion], Error>) {
        switch result {
        case .success(let completions):
            lastResults = completions
        case .failure:
            lastKey = nil
        }
        timeoutTask?.cancel()
        timeoutTask = nil
        continuation?.resume(with: result)
        continuation = nil
        pendingQuery = nil
    }

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let results = completer.results
        let fragment = completer.queryFragment
        Task { @MainActor in
            guard self.pendingQuery == fragment else { return }
            self.finish(.success(results))
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        let fragment = completer.queryFragment
        Task { @MainActor in
            guard self.pendingQuery == fragment else { return }
            self.finish(.failure(error))
        }
    }
}
