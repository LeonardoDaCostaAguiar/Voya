import CoreLocation
import Foundation

@MainActor
protocol LocationProviding {
    func currentCoordinate() async throws -> Coordinate
    func setBackgroundRideTracking(_ enabled: Bool)
    func requestAlwaysAuthorizationIfNeeded()
}

extension LocationProviding {
    func setBackgroundRideTracking(_ enabled: Bool) {}
    func requestAlwaysAuthorizationIfNeeded() {}
}

enum LocationAuthorizationPolicy {
    static func shouldRequestAlways(status: CLAuthorizationStatus) -> Bool {
        status == .authorizedWhenInUse
    }

    static func canTrackInBackground(status: CLAuthorizationStatus) -> Bool {
        status == .authorizedWhenInUse || status == .authorizedAlways
    }
}

enum LocationFixPolicy {
    static let maximumAccuracyMeters = 1000.0
    static let maximumAgeSeconds = 300.0
    static let maximumFutureSkewSeconds = 60.0
    static let freshMaximumAgeSeconds = 15.0
    static let freshMaximumAccuracyMeters = 100.0

    static func isFresh(horizontalAccuracy: Double, ageSeconds: TimeInterval) -> Bool {
        isAcceptable(horizontalAccuracy: horizontalAccuracy, ageSeconds: ageSeconds)
            && horizontalAccuracy <= freshMaximumAccuracyMeters
            && ageSeconds <= freshMaximumAgeSeconds
    }

    static func isAcceptable(horizontalAccuracy: Double, ageSeconds: TimeInterval) -> Bool {
        guard horizontalAccuracy.isFinite, ageSeconds.isFinite else { return false }
        return horizontalAccuracy >= 0
            && horizontalAccuracy <= maximumAccuracyMeters
            && ageSeconds >= -maximumFutureSkewSeconds
            && ageSeconds <= maximumAgeSeconds
    }

    static func isTransient(errorCode: CLError.Code) -> Bool {
        errorCode == .locationUnknown || errorCode == .network
    }
}

@MainActor
final class CoreLocationService: NSObject, LocationProviding, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<Coordinate, Error>?
    private var pendingRequestID = 0
    private var timeoutTask: Task<Void, Never>?
    private var backgroundTrackingDesired = false
    private var requestCounter = 0
    private var fallbackCoordinate: Coordinate?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func currentCoordinate() async throws -> Coordinate {
        let status = manager.authorizationStatus
        if status == .denied || status == .restricted {
            throw VoyaError.locationDenied
        }
        try Task.checkCancellation()
        requestCounter += 1
        let requestID = requestCounter
        pendingRequestID = requestID
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                if Task.isCancelled {
                    continuation.resume(throwing: CancellationError())
                    return
                }
                self.finishCurrent(with: .failure(VoyaError.locationUnavailable))
                self.continuation = continuation
                self.pendingRequestID = requestID
                self.fallbackCoordinate = nil
                if status == .notDetermined {
                    manager.requestWhenInUseAuthorization()
                } else {
                    self.beginFixRequest(requestID: requestID)
                }
            }
        } onCancel: {
            Task { @MainActor in
                self.finish(requestID: requestID, with: .failure(CancellationError()))
            }
        }
    }

    func requestAlwaysAuthorizationIfNeeded() {
        guard LocationAuthorizationPolicy.shouldRequestAlways(status: manager.authorizationStatus) else { return }
        manager.requestAlwaysAuthorization()
    }

    func setBackgroundRideTracking(_ enabled: Bool) {
        backgroundTrackingDesired = enabled
        if enabled {
            guard LocationAuthorizationPolicy.canTrackInBackground(status: manager.authorizationStatus) else { return }
            manager.allowsBackgroundLocationUpdates = true
            manager.pausesLocationUpdatesAutomatically = false
            manager.activityType = .automotiveNavigation
            manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
            manager.distanceFilter = 10
            manager.startUpdatingLocation()
        } else if continuation == nil {
            stopBackgroundTracking()
        }
    }

    private func stopBackgroundTracking() {
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = kCLDistanceFilterNone
    }

    private func beginFixRequest(requestID: Int) {
        manager.requestLocation()
        timeoutTask?.cancel()
        timeoutTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            guard !Task.isCancelled else { return }
            if let fallbackCoordinate {
                self.finish(requestID: requestID, with: .success(fallbackCoordinate))
            } else {
                self.finish(requestID: requestID, with: .failure(VoyaError.locationUnavailable))
            }
        }
    }

    private func finish(requestID: Int, with result: Result<Coordinate, Error>) {
        guard pendingRequestID == requestID else { return }
        finishCurrent(with: result)
    }

    private func finishCurrent(with result: Result<Coordinate, Error>) {
        guard let continuation else { return }
        self.continuation = nil
        fallbackCoordinate = nil
        timeoutTask?.cancel()
        timeoutTask = nil
        if !backgroundTrackingDesired {
            stopBackgroundTracking()
        }
        continuation.resume(with: result)
    }

    private func handleAuthorization(_ status: CLAuthorizationStatus) {
        if backgroundTrackingDesired, LocationAuthorizationPolicy.canTrackInBackground(status: status) {
            setBackgroundRideTracking(true)
        }
        guard continuation != nil else { return }
        switch status {
        case .authorizedWhenInUse, .authorizedAlways:
            if timeoutTask == nil {
                beginFixRequest(requestID: pendingRequestID)
            }
        case .denied, .restricted:
            finishCurrent(with: .failure(VoyaError.locationDenied))
        default:
            break
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let now = Date()
        let acceptable = locations.filter {
            LocationFixPolicy.isAcceptable(
                horizontalAccuracy: $0.horizontalAccuracy,
                ageSeconds: now.timeIntervalSince($0.timestamp)
            )
        }
        guard let location = acceptable.last else { return }
        let fresh = LocationFixPolicy.isFresh(
            horizontalAccuracy: location.horizontalAccuracy,
            ageSeconds: now.timeIntervalSince(location.timestamp)
        )
        let coordinate = Coordinate(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        )
        Task { @MainActor in
            guard self.continuation != nil else { return }
            if fresh {
                self.finishCurrent(with: .success(coordinate))
            } else {
                self.fallbackCoordinate = coordinate
                if !self.backgroundTrackingDesired {
                    manager.startUpdatingLocation()
                }
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let code = (error as? CLError)?.code
        Task { @MainActor in
            guard self.continuation != nil else { return }
            if let code, LocationFixPolicy.isTransient(errorCode: code) {
                manager.requestLocation()
                return
            }
            if code == .denied {
                self.finishCurrent(with: .failure(VoyaError.locationDenied))
            } else {
                self.finishCurrent(with: .failure(VoyaError.locationUnavailable))
            }
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.handleAuthorization(status)
        }
    }
}
