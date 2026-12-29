import Foundation
import Combine

@MainActor
final class RideViewModel: ObservableObject {
    @Published private(set) var status: RideStatus = .idle {
        didSet {
            location.setBackgroundRideTracking(Self.keepsRunningInBackground(status))
            syncLiveActivity()
            playHaptic(from: oldValue, to: status)
        }
    }
    @Published private(set) var userLocation: Coordinate?
    @Published private(set) var pickup: Coordinate?
    @Published private(set) var originAddress: String?
    @Published private(set) var customOrigin: Place?
    @Published private(set) var quote: RideQuote?
    @Published private(set) var destination: Place?
    @Published private(set) var vehicle: Vehicle?
    @Published private(set) var tripRoute: [Coordinate] = []
    @Published private(set) var vehicleDistance: Double = 0
    @Published private(set) var etaSeconds: Double = 0
    @Published private(set) var traveledMeters: Double = 0
    @Published private(set) var remainingMeters: Double = 0
    @Published private(set) var elapsedSeconds: Double = 0
    @Published private(set) var currentFare: Double = 0
    @Published private(set) var reportedProblem = false
    @Published private(set) var isChaseCameraEnabled = false
    @Published private(set) var isReplacingVehicle = false
    @Published private(set) var emergencyStage: EmergencyStage = .stopping
    @Published private(set) var emergencyNature: EmergencyNature?
    @Published private(set) var stopCoordinate: Coordinate?
    private(set) var rescueDispatchTask: Task<Void, Never>?
    @Published private(set) var rescueVehicle: Vehicle?
    @Published private(set) var displayRescueVehicle: Vehicle?
    @Published private(set) var isDispatchingRescue = false

    nonisolated static func keepsRunningInBackground(_ status: RideStatus) -> Bool {
        switch status {
        case .vehicleApproaching, .vehicleArrived, .inTrip, .emergencyStopped:
            return true
        case .idle, .quoted, .requesting, .completed:
            return false
        }
    }

    nonisolated static func catchUpSteps(elapsed: TimeInterval, tickInterval: Double) -> Int {
        guard tickInterval.isFinite, tickInterval > 0, elapsed.isFinite, elapsed > 0 else { return 1 }
        let missed = Int((elapsed / tickInterval).cappedNonNegative(480))
        return min(max(missed, 1), 480)
    }

    var helpOnWay: Bool {
        status == .emergencyStopped && (isDispatchingRescue || rescueVehicle != nil)
    }
    @Published private(set) var routeChanged = false
    @Published private(set) var isLoading = false
    @Published private(set) var isIdentifyingAddress = true
    @Published private(set) var identificationPhase: LoadingPhase = .locating
    @Published private(set) var identificationError: L10n?
    @Published private(set) var cameraTargets: [Coordinate] = []
    @Published private(set) var cameraToken = 0
    @Published private(set) var isChangingRoute = false
    @Published private(set) var speedKmh: Double = 0
    @Published private(set) var category: VehicleCategory = .comfort
    @Published private(set) var pointsBalance = 0
    @Published private(set) var awaitingFeedback = false
    @Published private(set) var siriRequest: SiriRequestState?
    @Published var errorKey: L10n?

    let originField: AutocompleteFieldViewModel
    let destinationField: AutocompleteFieldViewModel
    let routeField: AutocompleteFieldViewModel

    private(set) var selectionTask: Task<Void, Never>?
    private(set) var motionTask: Task<Void, Never>?
    @Published private(set) var displayVehicle: Vehicle?
    private(set) var displayTask: Task<Void, Never>?
    private(set) var isDisplayActive = true
    private var interpolator: MotionInterpolator?
    private var displayStart: Date?
    let center = VoyaCenterViewModel()
    private(set) var emergencyTask: Task<Void, Never>?
    private(set) var replacementTask: Task<Void, Never>?
    var onTripCompleted: ((TripSummary) -> Void)?
    var onFeedbackFinished: ((TripSummary) -> Void)?

    private let location: LocationProviding
    private let geocoder: GeocodingServicing
    private let directions: DirectionsServicing
    private let dispatcher: VehicleDispatching
    private let fareCalculator: FareCalculating
    private let discounts: DiscountProviding
    private let emergencyDelay: Duration
    private let ticks: TickSource
    private let trips: TripRepository
    private let points: PointsStoring
    private let settings: AppSettings
    private let liveActivity: TripLiveActivityManaging
    private let haptics: HapticFeedbackProviding
    private let arrivalNotifier: ArrivalNotifying
    private var arrivalAlertFired = false
    private var isRequestingCar = false
    private var lastActivitySignature: String?
    private var cancellables = Set<AnyCancellable>()
    private var pendingSummary: TripSummary?
    private let simulation: SimulationConfig
    private let approachPolicy: ApproachPolicy
    private let languageCode: String
    private let identificationTimeout: Duration
    private var identificationTimeoutTask: Task<Void, Never>?
    private let now: () -> Date

    private var approachTracker: RouteTracker?
    private var rescueTracker: RouteTracker?
    private var tripTracker: RouteTracker?
    private var tripStartedAt = Date()
    private var isLocating = false
    private var identificationGeneration = 0
    private var selectionGeneration = 0
    private var routeChangeGeneration = 0
    private var locationRefreshGeneration = 0
    private static let movementThreshold = 25.0
    private static let dispatchAttempts = 8

    init(
        location: LocationProviding,
        geocoder: GeocodingServicing,
        places: PlacesServicing,
        directions: DirectionsServicing,
        dispatcher: VehicleDispatching,
        fareCalculator: FareCalculating,
        discounts: DiscountProviding,
        ticks: TickSource,
        trips: TripRepository,
        points: PointsStoring,
        settings: AppSettings,
        liveActivity: TripLiveActivityManaging,
        haptics: HapticFeedbackProviding,
        arrivalNotifier: ArrivalNotifying = NoopArrivalNotifier(),
        simulation: SimulationConfig = .standard,
        approachPolicy: ApproachPolicy = .standard,
        emergencyDelay: Duration = .seconds(3),
        identificationTimeout: Duration = .seconds(10),
        languageCode: String = AppLanguage.current.code,
        debounceNanoseconds: UInt64 = 250_000_000,
        now: @escaping () -> Date = Date.init
    ) {
        self.location = location
        self.geocoder = geocoder
        self.directions = directions
        self.dispatcher = dispatcher
        self.fareCalculator = fareCalculator
        self.discounts = discounts
        self.emergencyDelay = emergencyDelay
        self.ticks = ticks
        self.trips = trips
        self.points = points
        self.settings = settings
        self.liveActivity = liveActivity
        self.haptics = haptics
        self.arrivalNotifier = arrivalNotifier
        self.pointsBalance = points.balance
        self.simulation = simulation
        self.approachPolicy = approachPolicy
        self.identificationTimeout = identificationTimeout
        self.languageCode = languageCode
        self.now = now
        originField = AutocompleteFieldViewModel(places: places, languageCode: languageCode, debounceNanoseconds: debounceNanoseconds)
        destinationField = AutocompleteFieldViewModel(places: places, languageCode: languageCode, debounceNanoseconds: debounceNanoseconds)
        routeField = AutocompleteFieldViewModel(places: places, languageCode: languageCode, debounceNanoseconds: debounceNanoseconds)
        wireFields()
        settings.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    var paymentMethod: PaymentMethod {
        settings.preferredPayment
    }

    var timeToDestinationSeconds: Double {
        remainingMeters.cappedNonNegative(100_000_000) / SpeedProfile.averageMetersPerSecond
    }

    var originCoordinate: Coordinate? {
        customOrigin?.coordinate ?? userLocation
    }

    var showsTabBar: Bool {
        status == .idle
    }

    var followsUserLocation: Bool {
        customOrigin == nil
    }

    var mapState: MapState {
        let showsTrip = status == .inTrip || status == .emergencyStopped
        let quoteRoute = showsQuoteRoute ? quote : nil
        let renderedVehicle = displayVehicle ?? vehicle
        let renderedRescueVehicle = displayRescueVehicle ?? rescueVehicle
        let approachVehicle = status == .vehicleApproaching ? renderedVehicle : renderedRescueVehicle
        var approachRoute = status == .vehicleApproaching ? (approachTracker?.remainingPoints ?? []) : (rescueTracker?.remainingPoints ?? [])
        if approachRoute.count > 1, let approachVehicle {
            approachRoute[0] = approachVehicle.coordinate
        }
        var renderedTripRoute = tripTracker?.remainingPoints ?? tripRoute
        if renderedTripRoute.count > 1, let renderedVehicle {
            renderedTripRoute[0] = renderedVehicle.coordinate
        }
        return MapState(
            user: showsTrip ? nil : originCoordinate,
            vehicle: renderedVehicle,
            route: showsTrip ? (helpOnWay ? [] : renderedTripRoute) : (quoteRoute?.route.points ?? []),
            approachRoute: approachRoute,
            chase: (showsTrip && isChaseCameraEnabled && !helpOnWay) ? renderedVehicle.map { ChaseCamera(coordinate: $0.coordinate, heading: $0.bearing) } : nil,
            origin: showsTrip && !helpOnWay ? pickup : nil,
            destination: showsTrip ? (helpOnWay ? nil : destination?.coordinate) : quoteRoute?.destination.coordinate,
            cameraTargets: cameraTargets,
            cameraToken: cameraToken,
            rescueVehicle: renderedRescueVehicle
        )
    }

    private var showsQuoteRoute: Bool {
        switch status {
        case .quoted, .requesting, .vehicleApproaching, .vehicleArrived:
            return true
        default:
            return false
        }
    }

    private var discountPercent: Int {
        quote?.discountPercent(for: category) ?? 0
    }

    func estimatedArrival(from reference: Date) -> Date? {
        guard let quote else { return nil }
        let waiting = status == .vehicleApproaching ? etaSeconds.cappedNonNegative(604_800) : 0
        return reference.addingTimeInterval(min(waiting + quote.route.durationSeconds.cappedNonNegative(604_800), 604_800))
    }

    var tripProgress: Double {
        let traveled = traveledMeters.finiteNonNegative
        let total = traveled + remainingMeters.finiteNonNegative
        guard total > 0 else { return 0 }
        return min(max(traveled / total, 0), 1)
    }

    private func liveActivityUpdate() -> TripActivityUpdate? {
        guard let quote else { return nil }
        let destination = destination ?? quote.destination
        let reference = now()
        let phase: TripActivityPhase
        let text: L10n
        let progress: Double
        let arrival: Date
        switch status {
        case .vehicleApproaching:
            phase = .approaching
            text = .activityApproaching
            progress = approachTracker?.progress ?? 0
            arrival = estimatedArrival(from: reference) ?? reference
        case .vehicleArrived:
            phase = .arrived
            text = .activityArrived
            progress = 0
            arrival = estimatedArrival(from: reference) ?? reference
        case .inTrip:
            phase = .inTrip
            text = .activityInTrip
            progress = tripProgress
            arrival = reference.addingTimeInterval(timeToDestinationSeconds)
        case .emergencyStopped:
            if helpOnWay {
                phase = .rescue
                text = .activityRescue
                progress = rescueTracker?.progress ?? 0
                arrival = reference.addingTimeInterval(etaSeconds)
            } else {
                phase = .paused
                text = .activityPaused
                progress = tripProgress
                arrival = reference.addingTimeInterval(timeToDestinationSeconds)
            }
        case .completed:
            phase = .completed
            text = .feedbackTitle
            progress = 1
            arrival = reference
        default:
            return nil
        }
        return TripActivityUpdate(
            attributes: TripActivityAttributes(
                categoryTitle: category.title,
                arrivalLabel: L10n.rideArrivalTime.localized,
                topCarImageName: category.mapSpriteName
            ),
            state: TripActivityAttributes.ContentState(
                phase: phase,
                statusText: text.localized,
                destinationTitle: destination.title,
                destinationAddress: destination.address,
                progress: progress,
                estimatedArrival: arrival
            )
        )
    }

    private func syncLiveActivity() {
        guard let update = liveActivityUpdate() else {
            if lastActivitySignature != nil {
                lastActivitySignature = nil
                liveActivity.present(nil)
            }
            return
        }
        let state = update.state
        let minute = Int((state.estimatedArrival.timeIntervalSince1970 / 60).cappedNonNegative(9_000_000_000_000))
        let signature = "\(state.phase.rawValue)|\(state.percent)|\(state.destinationTitle)|\(minute)"
        guard signature != lastActivitySignature else { return }
        lastActivitySignature = signature
        liveActivity.present(update)
    }

    private func playHaptic(from old: RideStatus, to new: RideStatus) {
        guard old != new else { return }
        switch (old, new) {
        case (.quoted, .requesting):
            haptics.play(.medium)
        case (_, .vehicleArrived):
            haptics.play(.success)
        case (.vehicleArrived, .inTrip):
            haptics.play(.heavy)
        case (.emergencyStopped, .inTrip):
            haptics.play(.medium)
        case (_, .emergencyStopped):
            haptics.play(.warning)
        case (_, .completed):
            haptics.play(.success)
        case (.requesting, .quoted), (.vehicleApproaching, .quoted), (.vehicleArrived, .quoted):
            haptics.play(.light)
        default:
            break
        }
    }

    func loadLocation() async {
        guard userLocation == nil, !isLocating else { return }
        identificationGeneration += 1
        let generation = identificationGeneration
        isLocating = true
        identificationPhase = .locating
        startIdentificationTimeout(generation: generation)
        defer {
            if identificationGeneration == generation {
                isLocating = false
            }
        }
        do {
            let coordinate = try await location.currentCoordinate()
            guard identificationGeneration == generation else { return }
            userLocation = coordinate
            pickup = coordinate
            focus([coordinate])
            syncOriginText()
            identificationPhase = .identifying
            let address = try? await geocoder.address(for: coordinate, languageCode: languageCode)
            guard identificationGeneration == generation else { return }
            originAddress = address
            syncOriginText()
            finishIdentification()
        } catch is CancellationError {
            guard identificationGeneration == generation else { return }
            finishIdentification()
        } catch {
            guard identificationGeneration == generation else { return }
            errorKey = VoyaError.message(for: error)
            finishIdentification()
        }
    }

    private func startIdentificationTimeout(generation: Int) {
        identificationTimeoutTask?.cancel()
        let timeout = identificationTimeout
        identificationTimeoutTask = Task { [weak self] in
            try? await Task.sleep(for: timeout)
            guard !Task.isCancelled, let self, self.identificationGeneration == generation else { return }
            self.failIdentification()
        }
    }

    private func failIdentification() {
        identificationTimeoutTask?.cancel()
        identificationTimeoutTask = nil
        identificationError = .errorLocationUnavailable
    }

    func retryIdentification() {
        guard identificationError != nil else { return }
        identificationGeneration += 1
        identificationError = nil
        isLocating = false
        Task { await loadLocation() }
    }

    func cancelIdentification() {
        guard isIdentifyingAddress else { return }
        identificationGeneration += 1
        identificationError = nil
        isLocating = false
        finishIdentification()
    }

    private func finishIdentification() {
        identificationTimeoutTask?.cancel()
        identificationTimeoutTask = nil
        identificationError = nil
        isIdentifyingAddress = false
    }

    func selectDestination(_ place: Place) async {
        guard status == .idle || status == .quoted else { return }
        selectionGeneration += 1
        let generation = selectionGeneration
        destination = place
        isLoading = true
        defer {
            if selectionGeneration == generation {
                isLoading = false
            }
        }
        if userLocation == nil {
            await loadLocation()
        } else {
            await refreshLocation()
        }
        guard selectionGeneration == generation else { return }
        guard let origin = originCoordinate else {
            restoreDestination()
            return
        }
        do {
            let route = try await directions.route(from: origin, to: place.coordinate)
            try Task.checkCancellation()
            guard selectionGeneration == generation else { return }
            let discount: Int
            if let current = quote, current.destination.id == place.id {
                discount = current.discountPercent
            } else {
                discount = discounts.nextPercent()
            }
            quote = RideQuote(
                destination: place,
                route: route,
                baseFare: fareCalculator.fare(
                    distanceMeters: route.distanceMeters,
                    durationSeconds: route.durationSeconds
                ),
                discountPercent: discount,
                minimumFare: fareCalculator.minimumFare,
                category: category
            )
            destination = place
            destinationField.setText(place.title)
            status = .quoted
            focus(route.points.isEmpty ? [origin, place.coordinate] : route.points)
        } catch is CancellationError {
            guard selectionGeneration == generation else { return }
            if destination?.id == place.id {
                restoreDestination()
            }
        } catch {
            guard selectionGeneration == generation else { return }
            restoreDestination()
            errorKey = VoyaError.message(for: error)
        }
    }

    func refreshLocation() async {
        locationRefreshGeneration += 1
        let generation = locationRefreshGeneration
        guard customOrigin == nil, let latest = try? await location.currentCoordinate() else { return }
        guard locationRefreshGeneration == generation, customOrigin == nil else { return }
        if let current = userLocation, current.distance(to: latest) < Self.movementThreshold {
            return
        }
        userLocation = latest
        pickup = latest
        syncOriginText()
        if let address = try? await geocoder.address(for: latest, languageCode: languageCode) {
            guard locationRefreshGeneration == generation else { return }
            originAddress = address
            syncOriginText()
        }
    }

    func setOrigin(_ place: Place?) async {
        guard status == .idle || status == .quoted else { return }
        customOrigin = place
        if place == nil {
            await refreshLocation()
        }
        originField.setText(originText)
        pickup = originCoordinate
        if let quote {
            await selectDestination(quote.destination)
        } else if let origin = originCoordinate {
            focus([origin])
        }
    }

    struct SiriRequestState: Equatable {
        var destinationTitle: String?
        var category: VehicleCategory
    }

    func beginSiriRequest(category: VehicleCategory) {
        siriRequest = SiriRequestState(destinationTitle: nil, category: category)
    }

    func updateSiriRequest(destinationTitle: String, category: VehicleCategory) {
        guard siriRequest != nil else { return }
        siriRequest = SiriRequestState(destinationTitle: destinationTitle, category: category)
    }

    func endSiriRequest() {
        siriRequest = nil
    }

    struct SiriQuoteSnapshot: Equatable {
        let status: RideStatus
        let quote: RideQuote?
        let destination: Place?
        let category: VehicleCategory
        let customOrigin: Place?
    }

    func siriQuoteSnapshot() -> SiriQuoteSnapshot {
        SiriQuoteSnapshot(status: status, quote: quote, destination: destination, category: category, customOrigin: customOrigin)
    }

    func restoreSiriQuoteSnapshot(_ snapshot: SiriQuoteSnapshot) {
        guard status == .idle || status == .quoted else { return }
        quote = snapshot.quote
        destination = snapshot.destination
        category = snapshot.category
        customOrigin = snapshot.customOrigin
        destinationField.setText(snapshot.destination?.title ?? "")
        status = snapshot.status
        errorKey = nil
    }

    func prepareSiriQuote(destination place: Place, category newCategory: VehicleCategory) async -> RideQuote? {
        guard status == .idle || status == .quoted else { return nil }
        customOrigin = nil
        category = newCategory
        await selectDestination(place)
        guard status == .quoted, let quote, quote.destination.id == place.id else { return nil }
        let locked = quote.with(category: newCategory).lockingSpokenFare()
        self.quote = locked
        return locked
    }

    func requestCarPreservingQuote() async {
        await requestCar(preserveQuote: true)
    }

    func requestCar(preserveQuote: Bool = false) async {
        guard status == .quoted, !isRequestingCar, var origin = originCoordinate else { return }
        location.requestAlwaysAuthorizationIfNeeded()
        isRequestingCar = true
        defer { isRequestingCar = false }
        if followsUserLocation, !preserveQuote {
            await refreshLocation()
            guard status == .quoted, let latest = originCoordinate else { return }
            if latest.distance(to: origin) >= Self.movementThreshold, let quote {
                await selectDestination(quote.destination)
            }
            guard status == .quoted, let updated = originCoordinate else { return }
            origin = updated
        }
        status = .requesting
        await dispatchVehicle(to: origin, avoiding: nil)
    }

    private func nextCandidate(near origin: Coordinate, avoiding code: String?) -> Vehicle {
        var candidate = dispatcher.dispatchVehicle(near: origin)
        guard let code else { return candidate }
        var attempts = 0
        while candidate.code == code, attempts < 5 {
            candidate = dispatcher.dispatchVehicle(near: origin)
            attempts += 1
        }
        return candidate
    }

    private func dispatchVehicle(to origin: Coordinate, avoiding excludedCode: String?) async {
        var lastError: Error?
        defer {
            if Task.isCancelled, status == .requesting {
                clearReplacement()
                reportedProblem = false
                status = .quoted
            }
        }
        for _ in 0..<Self.dispatchAttempts {
            let candidate = nextCandidate(near: origin, avoiding: excludedCode)
            do {
                let route = try await directions.route(from: candidate.coordinate, to: origin)
                guard status == .requesting, !Task.isCancelled else { return }
                guard approachPolicy.isAcceptable(route: route, origin: origin) else {
                    lastError = VoyaError.noRoute
                    continue
                }
                let tracker = RouteTracker(points: route.points)
                var placed = candidate
                placed.model = category.title
                placed.category = category
                placed.coordinate = tracker.position
                placed.bearing = tracker.bearing
                approachTracker = tracker
                vehicle = placed
                displayVehicle = placed
                vehicleDistance = tracker.totalDistance
                etaSeconds = tracker.totalDistance / simulation.speedMetersPerSecond
                isReplacingVehicle = false
                status = .vehicleApproaching
                focus((route.points.isEmpty ? [origin, candidate.coordinate] : route.points) + (quote?.route.points ?? []) + [origin])
                startMotion { $0.advanceApproach() }
                return
            } catch {
                guard status == .requesting, !Task.isCancelled else { return }
                lastError = error
            }
        }
        guard status == .requesting, !Task.isCancelled else { return }
        clearReplacement()
        reportedProblem = false
        status = .quoted
        errorKey = lastError.map { VoyaError.message(for: $0) } ?? .errorGeneric
    }

    func startTrip() {
        guard status == .vehicleArrived, let quote, let origin = originCoordinate else { return }
        pickup = origin
        destination = quote.destination
        tripRoute = quote.route.points
        let tracker = RouteTracker(points: quote.route.points)
        tripTracker = tracker
        traveledMeters = 0
        elapsedSeconds = 0
        remainingMeters = tracker.totalDistance
        currentFare = quote.finalFare(destinationID: quote.destination.id, routeChanged: false, recalculated: tripFare(distanceMeters: 0, durationSeconds: 0))
        routeChanged = false
        arrivalAlertFired = false
        tripStartedAt = now()
        vehicle?.coordinate = tracker.position
        displayVehicle = vehicle
        speedKmh = SpeedProfile.kmh(at: 0)
        isChaseCameraEnabled = true
        status = .inTrip
        arrivalNotifier.requestAuthorizationIfNeeded()
        evaluateArrivalAlert()
        focus(quote.route.points)
        startMotion { $0.advanceTrip() }
    }

    var completedSummary: TripSummary? {
        pendingSummary
    }

    var requiresCancellationFee: Bool {
        (status == .vehicleApproaching || status == .vehicleArrived) && !reportedProblem
    }

    var cancellationFee: Double {
        category.price(fromComfort: fareCalculator.minimumFare)
    }

    var pointsForCurrentQuote: Int {
        guard paymentMethod.earnsPoints, let quote else { return 0 }
        return PointsPolicy.points(for: quote.fare)
    }

    func selectCategory(_ newCategory: VehicleCategory) {
        guard status == .quoted, let current = quote else { return }
        category = newCategory
        quote = current.with(category: newCategory)
        haptics.play(.selection)
    }

    func selectPaymentMethod(_ method: PaymentMethod) {
        guard status == .idle || status == .quoted, PaymentCatalog.methods.contains(method) else { return }
        settings.preferredPaymentID = method.id
        haptics.play(.selection)
    }

    func skipFeedback() {
        guard awaitingFeedback, let summary = pendingSummary else { return }
        awaitingFeedback = false
        pendingSummary = nil
        onFeedbackFinished?(summary)
    }

    func submitFeedback(liked: Bool) {
        guard awaitingFeedback, var summary = pendingSummary else { return }
        do {
            try trips.updateFeedback(id: summary.id, liked: liked)
        } catch {
            errorKey = .errorSaveFailed
        }
        summary.liked = liked
        awaitingFeedback = false
        pendingSummary = nil
        onFeedbackFinished?(summary)
    }

    func cancelPayingFee() {
        guard requiresCancellationFee, let quote, let origin = pickup ?? originCoordinate else { return }
        let date = now()
        let summary = TripSummary(
            id: UUID(),
            originAddress: customOrigin?.address ?? originAddress ?? L10n.rideCurrentLocation.localized,
            destinationName: quote.destination.title,
            destinationAddress: quote.destination.address,
            origin: origin,
            destination: quote.destination.coordinate,
            distanceMeters: 0,
            durationSeconds: 0,
            price: cancellationFee,
            startedAt: date,
            endedAt: date,
            status: .canceled,
            vehicleCode: vehicle?.code ?? "",
            reportedProblem: false,
            routeChanged: false,
            category: category,
            paymentTitle: paymentMethod.summaryTitle
        )
        var saveError: L10n?
        do {
            try trips.save(summary)
        } catch {
            saveError = .errorSaveFailed
        }
        reset()
        errorKey = saveError
    }

    func reportProblem(_ issue: ProblemIssue) {
        guard status == .vehicleArrived, let current = vehicle, let origin = originCoordinate else { return }
        reportedProblem = true
        motionTask?.cancel()
        stopDisplayUpdates()
        approachTracker = nil
        vehicle = nil
        vehicleDistance = 0
        etaSeconds = 0
        isReplacingVehicle = true
        status = .requesting
        haptics.play(.warning)
        replacementTask = Task { [weak self] in
            await self?.dispatchVehicle(to: origin, avoiding: current.code)
        }
    }

    private func clearReplacement() {
        replacementTask?.cancel()
        replacementTask = nil
        isReplacingVehicle = false
    }

    func emergencyStop() {
        guard status == .inTrip else { return }
        motionTask?.cancel()
        stopDisplayUpdates()
        isChangingRoute = false
        routeField.setText("")
        speedKmh = 0
        emergencyStage = .stopping
        emergencyNature = nil
        status = .emergencyStopped
        emergencyTask?.cancel()
        let delay = emergencyDelay
        emergencyTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard let self, !Task.isCancelled, self.status == .emergencyStopped else { return }
            self.emergencyStage = .assistance
            self.haptics.play(.warning)
        }
    }

    func selectEmergencyNature(_ nature: EmergencyNature) {
        guard status == .emergencyStopped, emergencyStage == .assistance else { return }
        emergencyNature = nature
        guard !isDispatchingRescue, rescueVehicle == nil, let stop = tripTracker?.position ?? vehicle?.coordinate else { return }
        errorKey = nil
        stopCoordinate = stop
        isDispatchingRescue = true
        syncLiveActivity()
        focus([stop])
        rescueDispatchTask = Task { [weak self] in
            await self?.dispatchRescue(to: stop)
        }
    }

    private func dispatchRescue(to stop: Coordinate) async {
        var lastError: Error?
        defer {
            if Task.isCancelled, status == .emergencyStopped, isDispatchingRescue {
                isDispatchingRescue = false
                stopCoordinate = nil
                syncLiveActivity()
            }
        }
        for _ in 0..<Self.dispatchAttempts {
            let candidate = nextCandidate(near: stop, avoiding: vehicle?.code)
            guard candidate.code != vehicle?.code else {
                lastError = VoyaError.unknown
                continue
            }
            do {
                let route = try await directions.route(from: candidate.coordinate, to: stop)
                guard status == .emergencyStopped, isDispatchingRescue, !Task.isCancelled else { return }
                guard approachPolicy.isAcceptable(route: route, origin: stop) else {
                    lastError = VoyaError.noRoute
                    continue
                }
                let tracker = RouteTracker(points: route.points)
                var placed = candidate
                placed.model = category.title
                placed.category = category
                placed.coordinate = tracker.position
                placed.bearing = tracker.bearing
                rescueTracker = tracker
                rescueVehicle = placed
                displayRescueVehicle = placed
                vehicleDistance = tracker.remaining
                etaSeconds = tracker.remaining / simulation.speedMetersPerSecond
                isDispatchingRescue = false
                syncLiveActivity()
                focus(route.points.isEmpty ? [candidate.coordinate, stop] : route.points)
                startMotion { $0.advanceRescue() }
                return
            } catch {
                guard status == .emergencyStopped, isDispatchingRescue, !Task.isCancelled else { return }
                lastError = error
            }
        }
        isDispatchingRescue = false
        stopCoordinate = nil
        syncLiveActivity()
        errorKey = lastError.map { VoyaError.message(for: $0) } ?? .errorGeneric
    }

    private func clearRescue() {
        rescueDispatchTask?.cancel()
        rescueDispatchTask = nil
        motionTask?.cancel()
        stopDisplayUpdates()
        rescueTracker = nil
        rescueVehicle = nil
        displayRescueVehicle = nil
        isDispatchingRescue = false
        stopCoordinate = nil
    }


    func resumeTrip() {
        guard status == .emergencyStopped else { return }
        clearRescue()
        emergencyTask?.cancel()
        speedKmh = SpeedProfile.kmh(at: elapsedSeconds)
        status = .inTrip
        startMotion { $0.advanceTrip() }
    }

    func changeDestination(_ place: Place) async {
        guard status == .inTrip, let tracker = tripTracker else { return }
        routeChangeGeneration += 1
        let generation = routeChangeGeneration
        motionTask?.cancel()
        stopDisplayUpdates()
        isLoading = true
        defer {
            if routeChangeGeneration == generation {
                isLoading = false
                isChangingRoute = false
                routeField.setText("")
            }
        }
        do {
            let route = try await directions.route(from: tracker.position, to: place.coordinate)
            try Task.checkCancellation()
            guard routeChangeGeneration == generation else { return }
            guard status == .inTrip else { return }
            let newTracker = RouteTracker(points: route.points)
            tripTracker = newTracker
            tripRoute = route.points
            destination = place
            routeChanged = true
            remainingMeters = newTracker.totalDistance
            focus(route.points)
            syncLiveActivity()
            startMotion { $0.advanceTrip() }
        } catch is CancellationError {
            guard routeChangeGeneration == generation, status == .inTrip else { return }
            startMotion { $0.advanceTrip() }
        } catch {
            guard routeChangeGeneration == generation else { return }
            errorKey = VoyaError.message(for: error)
            if status == .inTrip {
                startMotion { $0.advanceTrip() }
            }
        }
    }

    func cancel() {
        selectionTask?.cancel()
        selectionTask = nil
        switch status {
        case .requesting, .vehicleApproaching, .vehicleArrived:
            motionTask?.cancel()
            stopDisplayUpdates()
            clearReplacement()
            approachTracker = nil
            vehicle = nil
            vehicleDistance = 0
            etaSeconds = 0
            reportedProblem = false
            status = .quoted
            if let quote {
                focus(quote.route.points)
            }
        case .quoted:
            quote = nil
            destination = nil
            destinationField.setText("")
            status = .idle
            if let origin = originCoordinate {
                focus([origin])
            }
        default:
            break
        }
    }

    func reset() {
        identificationGeneration += 1
        selectionGeneration += 1
        routeChangeGeneration += 1
        locationRefreshGeneration += 1
        siriRequest = nil
        arrivalAlertFired = false
        selectionTask?.cancel()
        selectionTask = nil
        motionTask?.cancel()
        stopDisplayUpdates()
        motionTask = nil
        rescueDispatchTask?.cancel()
        rescueDispatchTask = nil
        rescueTracker = nil
        rescueVehicle = nil
        displayRescueVehicle = nil
        isDispatchingRescue = false
        stopCoordinate = nil
        emergencyTask?.cancel()
        emergencyTask = nil
        center.reset()
        isChaseCameraEnabled = false
        emergencyStage = .stopping
        emergencyNature = nil
        speedKmh = 0
        category = .comfort
        awaitingFeedback = false
        pendingSummary = nil
        clearReplacement()
        approachTracker = nil
        tripTracker = nil
        quote = nil
        destination = nil
        vehicle = nil
        tripRoute = []
        vehicleDistance = 0
        etaSeconds = 0
        traveledMeters = 0
        remainingMeters = 0
        elapsedSeconds = 0
        currentFare = 0
        reportedProblem = false
        routeChanged = false
        errorKey = nil
        isLoading = false
        customOrigin = nil
        isChangingRoute = false
        destinationField.setText("")
        routeField.setText("")
        originField.setText(originText)
        status = .idle
        if let origin = userLocation {
            pickup = origin
            focus([origin])
        }
    }

    var originText: String {
        customOrigin?.title ?? originAddress ?? L10n.rideCurrentLocation.localized
    }

    func useCurrentLocation() async {
        await setOrigin(nil)
    }

    func originEditingEnded() {
        originField.dismissSuggestions()
        originField.setText(originText)
    }

    func destinationEditingEnded() {
        destinationField.dismissSuggestions()
        destinationField.setText(destination?.title ?? "")
    }

    func beginRouteChange() {
        guard status == .inTrip else { return }
        routeField.setText("")
        isChangingRoute = true
    }

    func cancelRouteChange() {
        isChangingRoute = false
        routeField.setText("")
    }

    private func wireFields() {
        originField.nearby = { [weak self] in self?.originCoordinate }
        destinationField.nearby = { [weak self] in self?.originCoordinate }
        routeField.nearby = { [weak self] in self?.tripTracker?.position ?? self?.originCoordinate }
        originField.onSelect = { [weak self] place in
            self?.handleOriginSelection(place)
        }
        destinationField.onSelect = { [weak self] place in
            self?.handleDestinationSelection(place)
        }
        routeField.onSelect = { [weak self] place in
            self?.handleRouteSelection(place)
        }
    }

    private func handleOriginSelection(_ place: Place) {
        guard status == .idle || status == .quoted else { return }
        customOrigin = place
        selectionTask?.cancel()
        selectionTask = Task { [weak self] in
            await self?.setOrigin(place)
        }
    }

    private func handleDestinationSelection(_ place: Place) {
        guard status == .idle || status == .quoted else { return }
        destination = place
        selectionTask?.cancel()
        selectionTask = Task { [weak self] in
            await self?.selectDestination(place)
        }
    }

    private func handleRouteSelection(_ place: Place) {
        guard status == .inTrip else { return }
        selectionTask?.cancel()
        selectionTask = Task { [weak self] in
            await self?.changeDestination(place)
        }
    }

    private func syncOriginText() {
        guard followsUserLocation, !originField.hasUserEdits else { return }
        originField.setText(originText)
    }

    private func restoreDestination() {
        destination = quote?.destination
        destinationField.setText(destination?.title ?? "")
    }

    private func startMotion(_ step: @escaping @MainActor (RideViewModel) -> Bool) {
        motionTask?.cancel()
        startDisplayUpdates()
        let stream = ticks.ticks(every: simulation.tickInterval)
        motionTask = Task { [weak self] in
            var lastTick = self?.now()
            for await _ in stream {
                guard let self, !Task.isCancelled else { return }
                let current = self.now()
                let elapsed = lastTick.map { current.timeIntervalSince($0) } ?? self.simulation.tickInterval
                lastTick = current
                let steps = Self.catchUpSteps(elapsed: elapsed, tickInterval: self.simulation.tickInterval)
                for _ in 0..<steps {
                    if step(self) { return }
                }
            }
        }
    }

    private func startDisplayUpdates() {
        stopDisplayUpdates()
        displayVehicle = vehicle
        displayRescueVehicle = rescueVehicle
        displayTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: self?.isDisplayActive == false ? 250_000_000 : 33_333_333)
                guard let self, !Task.isCancelled else { return }
                guard self.isDisplayActive else { continue }
                guard let start = self.displayStart else { continue }
                self.updateDisplayVehicle(elapsed: self.now().timeIntervalSince(start))
            }
        }
    }

    func setDisplayActive(_ active: Bool) {
        isDisplayActive = active
    }

    private func stopDisplayUpdates() {
        displayTask?.cancel()
        displayTask = nil
        interpolator = nil
        displayStart = nil
        displayVehicle = nil
        displayRescueVehicle = nil
    }

    func updateDisplayVehicle(elapsed: TimeInterval) {
        guard let interpolator, var current = rescueVehicle ?? vehicle else { return }
        let sample = interpolator.interpolated(at: elapsed)
        current.coordinate = sample.coordinate
        current.bearing = sample.bearing
        if rescueVehicle != nil {
            if displayRescueVehicle != current {
                displayRescueVehicle = current
            }
        } else if displayVehicle != current {
            displayVehicle = current
        }
    }

    private func rebuildInterpolator(fromTraveled: Double, fromBearing: Double, to tracker: RouteTracker, toBearing: Double) {
        guard var current = rescueVehicle ?? vehicle else { return }
        interpolator = MotionInterpolator(
            route: tracker,
            fromTraveled: fromTraveled,
            toTraveled: tracker.traveled,
            fromBearing: fromBearing,
            toBearing: toBearing,
            duration: simulation.tickInterval
        )
        displayStart = now()
        current.coordinate = tracker.sample(atTraveled: fromTraveled).coordinate
        current.bearing = fromBearing
        if rescueVehicle != nil {
            displayRescueVehicle = current
        } else {
            displayVehicle = current
        }
    }

    nonisolated static func smoothedBearing(current: Double, target: Double, factor: Double = 0.4) -> Double {
        let safeCurrent = current.isFinite ? current : 0
        let safeTarget = target.isFinite ? target : safeCurrent
        let safeFactor = factor.isFinite ? min(max(factor, 0), 1) : 0
        return MotionInterpolator.normalizedBearing(
            safeCurrent + MotionInterpolator.shortestDelta(from: safeCurrent, to: safeTarget) * safeFactor
        )
    }

    private func advanceApproach() -> Bool {
        guard var tracker = approachTracker else { return true }
        let previousTraveled = tracker.traveled
        let previousBearing = vehicle?.bearing ?? tracker.bearing
        tracker.advance(by: simulation.metersPerTick)
        approachTracker = tracker
        vehicle?.coordinate = tracker.position
        vehicle?.bearing = Self.smoothedBearing(current: vehicle?.bearing ?? tracker.bearing, target: tracker.bearing)
        rebuildInterpolator(fromTraveled: previousTraveled, fromBearing: previousBearing, to: tracker, toBearing: vehicle?.bearing ?? tracker.bearing)
        vehicleDistance = tracker.remaining
        etaSeconds = tracker.remaining / simulation.speedMetersPerSecond
        syncLiveActivity()
        if tracker.isFinished {
            status = .vehicleArrived
            return true
        }

        return false
    }

    private func advanceRescue() -> Bool {
        guard var tracker = rescueTracker else { return true }
        let previousTraveled = tracker.traveled
        let previousBearing = rescueVehicle?.bearing ?? tracker.bearing
        tracker.advance(by: simulation.metersPerTick)
        rescueTracker = tracker
        rescueVehicle?.coordinate = tracker.position
        rescueVehicle?.bearing = Self.smoothedBearing(current: previousBearing, target: tracker.bearing)
        rebuildInterpolator(fromTraveled: previousTraveled, fromBearing: previousBearing, to: tracker, toBearing: rescueVehicle?.bearing ?? tracker.bearing)
        vehicleDistance = tracker.remaining
        etaSeconds = tracker.remaining / simulation.speedMetersPerSecond
        syncLiveActivity()
        if tracker.isFinished {
            clearRescue()
            finishTrip(status: .emergencyStopped)
            return true
        }
        return false
    }

    private func advanceTrip() -> Bool {
        guard var tracker = tripTracker else { return true }
        let before = tracker.traveled
        let previousBearing = vehicle?.bearing ?? tracker.bearing
        tracker.advance(by: SpeedProfile.metersPerSecond(at: elapsedSeconds) * simulation.secondsPerTick)
        tripTracker = tracker
        traveledMeters += tracker.traveled - before
        elapsedSeconds += simulation.secondsPerTick
        speedKmh = SpeedProfile.kmh(at: elapsedSeconds)
        remainingMeters = tracker.remaining
        currentFare = lockedTripFare(recalculated: tripFare(distanceMeters: traveledMeters, durationSeconds: elapsedSeconds))
        vehicle?.coordinate = tracker.position
        vehicle?.bearing = Self.smoothedBearing(current: vehicle?.bearing ?? tracker.bearing, target: tracker.bearing)
        rebuildInterpolator(fromTraveled: before, fromBearing: previousBearing, to: tracker, toBearing: vehicle?.bearing ?? tracker.bearing)
        syncLiveActivity()
        if tracker.isFinished {
            finishTrip(status: .completed)
            return true
        }
        evaluateArrivalAlert()
        return false
    }

    private func evaluateArrivalAlert() {
        guard status == .inTrip,
              ArrivalAlertPolicy.shouldFire(remainingMeters: remainingMeters, alreadyFired: arrivalAlertFired) else { return }
        arrivalAlertFired = true
        haptics.play(.success)
        arrivalNotifier.notifyArrival(title: L10n.arrivalAlertTitle.localized, body: DayPeriod.period(for: now()).messageKey.localized)
    }

    private func tripFare(distanceMeters: Double, durationSeconds: Double) -> Double {
        PriceDiscount.apply(
            category.price(fromComfort: fareCalculator.fare(distanceMeters: distanceMeters, durationSeconds: durationSeconds)),
            percent: discountPercent,
            minimumFare: category.price(fromComfort: fareCalculator.minimumFare)
        )
    }

    private func lockedTripFare(recalculated: Double) -> Double {
        guard let quote, let destination else { return recalculated }
        return quote.finalFare(destinationID: destination.id, routeChanged: routeChanged, recalculated: recalculated)
    }

    private func finishTrip(status tripStatus: TripStatus) {
        guard status == .inTrip || status == .emergencyStopped, let destination, let pickup else { return }
        motionTask?.cancel()
        stopDisplayUpdates()
        emergencyTask?.cancel()
        speedKmh = 0
        let price = lockedTripFare(recalculated: tripFare(distanceMeters: traveledMeters, durationSeconds: elapsedSeconds))
        let fullPrice = category.price(
            fromComfort: fareCalculator.fare(distanceMeters: traveledMeters, durationSeconds: elapsedSeconds)
        )
        let saved = (fullPrice.finiteNonNegative - price.finiteNonNegative).roundedMoney
        let earnedPoints = paymentMethod.earnsPoints ? PointsPolicy.points(for: price) : 0
        let summary = TripSummary(
            id: UUID(),
            originAddress: customOrigin?.address ?? originAddress ?? L10n.rideCurrentLocation.localized,
            destinationName: destination.title,
            destinationAddress: destination.address,
            origin: pickup,
            destination: destination.coordinate,
            distanceMeters: traveledMeters,
            durationSeconds: elapsedSeconds,
            price: price,
            startedAt: tripStartedAt,
            endedAt: now(),
            status: tripStatus,
            vehicleCode: vehicle?.code ?? "",
            reportedProblem: reportedProblem,
            routeChanged: routeChanged,
            category: category,
            paymentTitle: paymentMethod.summaryTitle,
            pointsEarned: earnedPoints,
            savedAmount: saved
        )
        do {
            try trips.save(summary)
        } catch {
            errorKey = .errorSaveFailed
        }
        points.add(earnedPoints)
        pointsBalance = points.balance
        pendingSummary = summary
        awaitingFeedback = true
        status = .completed
        onTripCompleted?(summary)
    }

    private func focus(_ targets: [Coordinate]) {
        cameraTargets = targets
        cameraToken += 1
    }
}
