import Foundation

protocol VehicleDispatching {
    func dispatchVehicle(near coordinate: Coordinate) -> Vehicle
}

struct VehicleDispatcher: VehicleDispatching {
    let minimumRadius: Double
    let maximumRadius: Double
    let random: (ClosedRange<Double>) -> Double

    init(
        minimumRadius: Double = 300,
        maximumRadius: Double = 1800,
        random: @escaping (ClosedRange<Double>) -> Double = { Double.random(in: $0) }
    ) {
        let lower = minimumRadius.cappedNonNegative(100_000)
        let upper = maximumRadius.cappedNonNegative(100_000)
        self.minimumRadius = min(lower, upper)
        self.maximumRadius = max(lower, upper)
        self.random = random
    }

    func dispatchVehicle(near coordinate: Coordinate) -> Vehicle {
        let distance = random(minimumRadius...maximumRadius).cappedNonNegative(maximumRadius)
        let bearing = random(0...359.999).cappedNonNegative(359.999)
        let position = coordinate.offset(distanceMeters: distance, bearingDegrees: bearing)
        let number = max(1000, Int(random(1000...9999).cappedNonNegative(9999)))
        return Vehicle(
            code: "VY-\(number)",
            model: "Voya Aurora",
            coordinate: position,
            bearing: MotionInterpolator.normalizedBearing(bearing + 180)
        )
    }
}

struct ApproachPolicy: Equatable {
    let maximumRadius: Double
    let maximumRouteDistance: Double

    static let standard = ApproachPolicy(maximumRadius: 2000, maximumRouteDistance: 5000)

    func isAcceptable(route: RoutePath, origin: Coordinate) -> Bool {
        guard route.points.count > 1, route.distanceMeters > 0, let start = route.points.first else { return false }
        return start.distance(to: origin) <= maximumRadius && route.distanceMeters <= maximumRouteDistance
    }
}
