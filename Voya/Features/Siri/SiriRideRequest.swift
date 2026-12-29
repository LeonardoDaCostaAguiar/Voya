import Foundation

enum SiriDestinationChoice: Equatable {
    case single(PlaceSuggestion)
    case ambiguous([PlaceSuggestion])
    case none
}

enum SiriDestinationResolver {
    static func normalized(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "pt_BR"))
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    static let stopwords: Set<String> = ["de", "da", "do", "das", "dos", "e", "a", "o", "as", "os", "em", "no", "na", "para", "pro", "pra", "ao", "aos", "the", "of", "el", "la", "los", "las", "en", "y", "to"]

    private static let genericSingleTokens: Set<String> = [
        "shopping", "mall", "centro", "rua", "avenida", "av", "alameda",
        "estrada", "rodovia", "travessa", "praca", "largo"
    ]

    private static func meaningfulTokens(_ text: String) -> Set<String> {
        Set(normalized(text).split(separator: " ").map(String.init)).subtracting(stopwords)
    }

    private static func tokenMatches(_ token: String, in tokens: Set<String>) -> Bool {
        if tokens.contains(token) { return true }
        guard token.count >= 4 else { return false }
        return tokens.contains {
            $0.count >= 4 && ($0.hasPrefix(token) || token.hasPrefix($0) || isNearMiss(token, $0))
        }
    }

    private static func isNearMiss(_ lhs: String, _ rhs: String) -> Bool {
        guard lhs.count >= 5, rhs.count >= 5, abs(lhs.count - rhs.count) <= 1 else { return false }
        let a = Array(lhs)
        let b = Array(rhs)
        if a.count == b.count {
            return zip(a, b).filter { $0 != $1 }.count <= 1
        }
        let shorter = a.count < b.count ? a : b
        let longer = a.count < b.count ? b : a
        var index = 0
        var skipped = false
        for character in longer {
            if index < shorter.count, shorter[index] == character {
                index += 1
            } else if !skipped {
                skipped = true
            } else {
                return false
            }
        }
        return true
    }

    static func possibleOptions(query: String, suggestions: [PlaceSuggestion]) -> [PlaceSuggestion] {
        let queryTokens = meaningfulTokens(query)
        guard !queryTokens.isEmpty else { return [] }
        if queryTokens.count == 1, let only = queryTokens.first, genericSingleTokens.contains(only) {
            return []
        }
        var seen = Set<String>()
        return suggestions
            .filter { seen.insert(normalized($0.fullText)).inserted }
            .map { suggestion -> (PlaceSuggestion, Int) in
                let primary = meaningfulTokens(suggestion.primaryText)
                let secondary = meaningfulTokens(suggestion.secondaryText)
                let primaryHits = queryTokens.filter { tokenMatches($0, in: primary) }.count
                let secondaryHits = queryTokens.filter { tokenMatches($0, in: secondary) }.count
                return (suggestion, primaryHits * 10 + secondaryHits * 3 + score(query: query, suggestion: suggestion) / 10)
            }
            .filter { $0.1 > 0 }
            .sorted { $0.1 > $1.1 }
            .prefix(4)
            .map { $0.0 }
    }

    static func score(query: String, suggestion: PlaceSuggestion) -> Int {
        let query = normalized(query)
        let primary = normalized(suggestion.primaryText)
        guard !query.isEmpty, !primary.isEmpty else { return 0 }
        let queryTokens = meaningfulTokens(query)
        let primaryTokens = meaningfulTokens(primary)
        let secondaryTokens = meaningfulTokens(suggestion.secondaryText)
        guard !queryTokens.isEmpty else { return 0 }
        if queryTokens.count == 1, let only = queryTokens.first, genericSingleTokens.contains(only) {
            return 0
        }
        let cityBonus = queryTokens.subtracting(primaryTokens).intersection(secondaryTokens).isEmpty ? 0 : 15
        if primary == query { return min(100, 100 + cityBonus) }
        if queryTokens.allSatisfy({ tokenMatches($0, in: primaryTokens) }) { return min(100, 90 + cityBonus) }
        if primaryTokens.allSatisfy({ tokenMatches($0, in: queryTokens) }) { return min(100, 80 + cityBonus) }
        let shared = queryTokens.filter { tokenMatches($0, in: primaryTokens) }.count
        let sharedSecondary = queryTokens.filter { tokenMatches($0, in: secondaryTokens) }.count
        let primaryOnly = queryTokens.filter {
            tokenMatches($0, in: primaryTokens) && !tokenMatches($0, in: secondaryTokens)
        }.count
        guard shared + sharedSecondary >= min(2, queryTokens.count), primaryOnly > 0 || sharedSecondary >= 2 else { return 0 }
        return min(100, 50 + shared * 10 + sharedSecondary * 5 - abs(queryTokens.count - primaryTokens.count) + cityBonus)
    }

    static func choose(query: String, suggestions: [PlaceSuggestion]) -> SiriDestinationChoice {
        var seen = Set<String>()
        let unique = suggestions.filter { seen.insert(normalized($0.fullText)).inserted }
        let scored = unique
            .map { (suggestion: $0, score: score(query: query, suggestion: $0)) }
            .filter { $0.score > 0 }
            .sorted { $0.score > $1.score }
        guard let best = scored.first, best.score >= 50 else { return .none }
        let topTier = scored.filter { $0.score >= best.score - 5 }.map { $0.suggestion }
        if topTier.count == 1 {
            return .single(topTier[0])
        }
        return .ambiguous(Array(topTier.prefix(4)))
    }
}

enum SiriDestinationQueryVariants {
    static let genericNameTokens: Set<String> = ["shopping", "mall"]

    private static let nonDistinctiveTokens: Set<String> = [
        "shopping", "mall", "center", "centre", "centro",
        "rua", "avenida", "av", "alameda", "estrada", "rodovia", "travessa", "praca", "largo",
        "parque", "mercado", "municipal", "aeroporto", "hospital", "escola", "universidade",
        "igreja", "praia", "hotel", "restaurante", "farmacia", "banco", "estacao", "terminal"
    ]

    static func variants(for query: String) -> [String] {
        var trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let fillers = ["quero ir para ", "quero ir pro ", "quero ir pra ", "ir para ", "para o ", "para a ", "para ", "pro ", "pra ", "ao ", "à ", "a "]
        let lowered = trimmed.lowercased()
        if let filler = fillers.first(where: { lowered.hasPrefix($0) }) {
            trimmed = String(trimmed.dropFirst(filler.count)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard !trimmed.isEmpty else { return [] }
        let tokens = trimmed
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        guard tokens.count > 1 else { return [trimmed] }
        var result = [trimmed]
        func append(_ candidate: String) {
            let normalizedCandidate = SiriDestinationResolver.normalized(candidate)
            guard !normalizedCandidate.isEmpty,
                  !result.contains(where: { SiriDestinationResolver.normalized($0) == normalizedCandidate }) else {
                return
            }
            result.append(candidate)
        }
        let normalizedTokens = tokens.map { SiriDestinationResolver.normalized($0) }
        if let first = normalizedTokens.first, genericNameTokens.contains(first) {
            append((Array(tokens.dropFirst()) + [tokens[0]]).joined(separator: " "))
        } else if let last = normalizedTokens.last, genericNameTokens.contains(last) {
            append(([tokens[tokens.count - 1]] + Array(tokens.dropLast())).joined(separator: " "))
        }
        let withoutGeneric = zip(tokens, normalizedTokens)
            .filter { !genericNameTokens.contains($0.1) }
            .map { $0.0 }
        if !withoutGeneric.isEmpty, withoutGeneric.count < tokens.count {
            append(withoutGeneric.joined(separator: " "))
        }
        if let distinctive = distinctiveToken(tokens: tokens, normalizedTokens: normalizedTokens) {
            append(distinctive)
        }
        return result
    }

    private static func distinctiveToken(tokens: [String], normalizedTokens: [String]) -> String? {
        var best: (token: String, length: Int)?
        for (token, normalized) in zip(tokens, normalizedTokens) {
            guard normalized.count >= 3,
                  normalized.contains(where: { $0.isLetter }),
                  !nonDistinctiveTokens.contains(normalized),
                  !SiriDestinationResolver.stopwords.contains(normalized) else {
                continue
            }
            if let current = best, normalized.count <= current.length {
                continue
            }
            best = (token, normalized.count)
        }
        return best?.token
    }
}

enum SiriApproachEstimate {
    static let averageDispatchRadiusMeters = 1050.0

    static let maximumMinutes = 999

    static func minutes(speedMetersPerSecond: Double, timeScale: Double = 1) -> Int {
        let effective = speedMetersPerSecond * timeScale
        guard effective.isFinite, effective > 0 else { return 1 }
        let value = (averageDispatchRadiusMeters / effective / 60).rounded(.up)
        return max(1, Int(value.cappedNonNegative(Double(maximumMinutes)).rounded(.up)))
    }

    static func minutes(etaSeconds: Double, timeScale: Double = 1) -> Int {
        guard etaSeconds.isFinite, timeScale.isFinite, timeScale > 0 else { return 1 }
        let value = (max(etaSeconds, 0) / timeScale / 60).rounded(.up)
        return max(1, Int(value.cappedNonNegative(Double(maximumMinutes)).rounded(.up)))
    }
}

enum SiriRideDialog {
    static func confirmation(category: VehicleCategory, destinationTitle: String, fare: Double, minutes: Int, locale: Locale = AppLanguage.current.locale, bundle: Bundle = .main) -> String {
        let minutes = min(max(minutes, 1), SiriApproachEstimate.maximumMinutes)
        let key: L10n = minutes == 1 ? .siriConfirmationOne : .siriConfirmation
        return String(
            format: key.localized(in: bundle),
            category.title.replacingOccurrences(of: "Voya ", with: ""),
            destinationTitle,
            Formatters.currency(fare, locale: locale),
            minutes
        )
    }

    static func dispatched(category: VehicleCategory, destinationTitle: String, minutes: Int, bundle: Bundle = .main) -> String {
        let minutes = min(max(minutes, 1), SiriApproachEstimate.maximumMinutes)
        let key: L10n = minutes == 1 ? .siriDispatchedOne : .siriDispatched
        return String(
            format: key.localized(in: bundle),
            category.title.replacingOccurrences(of: "Voya ", with: ""),
            destinationTitle,
            minutes
        )
    }
}

enum SiriRideError: Error, Equatable {
    case rideInProgress
    case noLocation
    case destinationNotFound
    case dispatchFailed
    case requestChanged
    case completedPending
    case networkFailed

    var dialog: String {
        dialog(in: .main)
    }

    func dialog(in bundle: Bundle) -> String {
        switch self {
        case .rideInProgress: return L10n.siriRideInProgress.localized(in: bundle)
        case .noLocation: return L10n.siriNoLocation.localized(in: bundle)
        case .destinationNotFound: return L10n.siriNotFound.localized(in: bundle)
        case .dispatchFailed: return L10n.siriDispatchFailed.localized(in: bundle)
        case .requestChanged: return L10n.siriRequestChanged.localized(in: bundle)
        case .completedPending: return L10n.siriCompletedPending.localized(in: bundle)
        case .networkFailed: return L10n.siriNetworkFailed.localized(in: bundle)
        }
    }
}

struct SiriPreparedRide: Equatable {
    let token: UUID
    let destination: Place
    let category: VehicleCategory
    let fare: Double
    let estimatedMinutes: Int
    let snapshot: RideViewModel.SiriQuoteSnapshot

    var spokenDestination: String {
        destination.address.isEmpty || destination.address == destination.title
            ? destination.title
            : "\(destination.title), \(destination.address)"
    }

    var confirmationDialog: String {
        SiriRideDialog.confirmation(
            category: category,
            destinationTitle: spokenDestination,
            fare: fare,
            minutes: estimatedMinutes
        )
    }
}

@MainActor
final class SiriRideService {
    private struct RequestLease {
        let token: UUID
        let startedAt: Date
        let snapshot: RideViewModel.SiriQuoteSnapshot
        weak var viewModel: RideViewModel?
        var watchdog: Task<Void, Never>?
    }

    nonisolated static let defaultLeaseDuration: TimeInterval = 180

    private static var lease: RequestLease?

    private let viewModel: RideViewModel
    private let places: PlacesServicing
    private let languageCode: String
    private let simulation: SimulationConfig
    private let leaseDuration: TimeInterval
    private let now: () -> Date

    init(
        viewModel: RideViewModel,
        places: PlacesServicing,
        languageCode: String = AppLanguage.current.code,
        simulation: SimulationConfig = .standard,
        leaseDuration: TimeInterval = SiriRideService.defaultLeaseDuration,
        now: @escaping () -> Date = Date.init
    ) {
        self.viewModel = viewModel
        self.places = places
        self.languageCode = languageCode
        self.simulation = simulation
        self.leaseDuration = max(leaseDuration, 0)
        self.now = now
    }

    func prepare(
        destinationQuery: String,
        category: VehicleCategory,
        disambiguate: ([PlaceSuggestion]) async throws -> PlaceSuggestion
    ) async throws -> SiriPreparedRide {
        Self.expireStaleLease(at: now(), leaseDuration: leaseDuration)
        guard Self.lease == nil else {
            throw SiriRideError.rideInProgress
        }
        if viewModel.status == .completed {
            throw SiriRideError.completedPending
        }
        guard viewModel.status == .idle || viewModel.status == .quoted else {
            throw SiriRideError.rideInProgress
        }
        guard !destinationQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SiriRideError.destinationNotFound
        }
        let token = UUID()
        let snapshot = viewModel.siriQuoteSnapshot()
        Self.lease = RequestLease(token: token, startedAt: now(), snapshot: snapshot, viewModel: viewModel, watchdog: nil)
        Self.lease?.watchdog = makeWatchdog(token: token)
        viewModel.beginSiriRequest(category: category)
        do {
            return try await prepareLocked(token: token, destinationQuery: destinationQuery, category: category, snapshot: snapshot, disambiguate: disambiguate)
        } catch {
            if Self.lease?.token == token {
                Self.clearLease()
                viewModel.restoreSiriQuoteSnapshot(snapshot)
                viewModel.endSiriRequest()
            }
            throw error
        }
    }

    private func makeWatchdog(token: UUID) -> Task<Void, Never> {
        let duration = leaseDuration
        let now = now
        return Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            guard !Task.isCancelled else { return }
            Self.expireStaleLease(at: now(), leaseDuration: duration, onlyToken: token)
        }
    }

    private static func expireStaleLease(at date: Date, leaseDuration: TimeInterval, onlyToken: UUID? = nil) {
        guard let current = lease else { return }
        if let onlyToken, current.token != onlyToken { return }
        guard date.timeIntervalSince(current.startedAt) >= leaseDuration else { return }
        clearLease()
        current.viewModel?.restoreSiriQuoteSnapshot(current.snapshot)
        current.viewModel?.endSiriRequest()
    }

    private static func clearLease() {
        lease?.watchdog?.cancel()
        lease = nil
    }

    private func prepareLocked(
        token: UUID,
        destinationQuery: String,
        category: VehicleCategory,
        snapshot: RideViewModel.SiriQuoteSnapshot,
        disambiguate: ([PlaceSuggestion]) async throws -> PlaceSuggestion
    ) async throws -> SiriPreparedRide {
        if viewModel.status == .completed {
            throw SiriRideError.completedPending
        }
        guard viewModel.status == .idle || viewModel.status == .quoted else {
            throw SiriRideError.rideInProgress
        }
        let query = destinationQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            throw SiriRideError.destinationNotFound
        }
        if viewModel.userLocation == nil {
            try await loadLocationWithTimeout()
        }
        try Task.checkCancellation()
        guard let origin = viewModel.userLocation else {
            throw SiriRideError.noLocation
        }
        let chosen = try await resolveDestination(query: query, near: origin, disambiguate: disambiguate)
        try Task.checkCancellation()
        let place: Place
        do {
            place = try await places.place(for: chosen, languageCode: languageCode)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            if VoyaError.classified(error) == .noResults {
                throw SiriRideError.destinationNotFound
            }
            throw SiriRideError.networkFailed
        }
        try Task.checkCancellation()
        guard let quote = await viewModel.prepareSiriQuote(destination: place, category: category) else {
            if viewModel.userLocation == nil {
                throw SiriRideError.noLocation
            }
            throw SiriRideError.dispatchFailed
        }
        try Task.checkCancellation()
        guard Self.lease?.token == token else {
            throw SiriRideError.requestChanged
        }
        viewModel.errorKey = nil
        viewModel.updateSiriRequest(destinationTitle: place.title, category: category)
        return SiriPreparedRide(
            token: token,
            destination: place,
            category: category,
            fare: quote.fare,
            estimatedMinutes: SiriApproachEstimate.minutes(
                speedMetersPerSecond: simulation.speedMetersPerSecond,
                timeScale: simulation.timeScale
            ),
            snapshot: snapshot
        )
    }

    private func resolveDestination(
        query: String,
        near origin: Coordinate,
        disambiguate: ([PlaceSuggestion]) async throws -> PlaceSuggestion
    ) async throws -> PlaceSuggestion {
        var sawSearchFailure = false
        var collected: [PlaceSuggestion] = []
        for variant in SiriDestinationQueryVariants.variants(for: query) {
            try Task.checkCancellation()
            let suggestions: [PlaceSuggestion]
            do {
                suggestions = try await places.suggestions(for: variant, near: origin, languageCode: languageCode)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                if VoyaError.classified(error) != .noResults {
                    sawSearchFailure = true
                }
                continue
            }
            try Task.checkCancellation()
            collected.append(contentsOf: suggestions)
            switch SiriDestinationResolver.choose(query: query, suggestions: suggestions) {
            case .single(let suggestion):
                return suggestion
            case .ambiguous(let options):
                return try await disambiguate(options)
            case .none:
                continue
            }
        }
        let possible = SiriDestinationResolver.possibleOptions(query: query, suggestions: collected)
        if !possible.isEmpty {
            return try await disambiguate(possible)
        }
        if sawSearchFailure {
            throw SiriRideError.networkFailed
        }
        throw SiriRideError.destinationNotFound
    }

    func cancel(_ prepared: SiriPreparedRide) {
        Self.expireStaleLease(at: now(), leaseDuration: leaseDuration, onlyToken: prepared.token)
        guard Self.lease?.token == prepared.token else { return }
        Self.clearLease()
        viewModel.restoreSiriQuoteSnapshot(prepared.snapshot)
        viewModel.endSiriRequest()
    }

    func confirm(_ prepared: SiriPreparedRide) async throws -> String {
        Self.expireStaleLease(at: now(), leaseDuration: leaseDuration, onlyToken: prepared.token)
        guard Self.lease?.token == prepared.token else {
            throw SiriRideError.requestChanged
        }
        defer {
            if Self.lease?.token == prepared.token {
                Self.clearLease()
                viewModel.endSiriRequest()
            }
        }
        guard viewModel.status == .quoted,
              let quote = viewModel.quote,
              quote.destination.id == prepared.destination.id,
              quote.category == prepared.category,
              quote.fare == prepared.fare,
              quote.spokenFare == prepared.fare else {
            throw SiriRideError.requestChanged
        }
        do {
            try Task.checkCancellation()
        } catch {
            viewModel.restoreSiriQuoteSnapshot(prepared.snapshot)
            throw error
        }
        await viewModel.requestCarPreservingQuote()
        guard viewModel.status == .vehicleApproaching || viewModel.status == .vehicleArrived else {
            throw SiriRideError.dispatchFailed
        }
        viewModel.errorKey = nil
        return SiriRideDialog.dispatched(
            category: prepared.category,
            destinationTitle: prepared.spokenDestination,
            minutes: SiriApproachEstimate.minutes(etaSeconds: viewModel.etaSeconds, timeScale: simulation.timeScale)
        )
    }

    private func loadLocationWithTimeout() async throws {
        let viewModel = viewModel
        let loading = Task { @MainActor in
            await viewModel.loadLocation()
        }
        defer {
            if viewModel.userLocation == nil {
                loading.cancel()
            }
        }
        for _ in 0..<80 {
            if viewModel.userLocation != nil { return }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
    }
}
