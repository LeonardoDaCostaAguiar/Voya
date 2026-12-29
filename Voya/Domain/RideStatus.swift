import Foundation

enum RideStatus: Equatable, Sendable {
    case idle
    case quoted
    case requesting
    case vehicleApproaching
    case vehicleArrived
    case inTrip
    case emergencyStopped
    case completed
}

struct SimulationConfig: Equatable, Sendable {
    let speedMetersPerSecond: Double
    let timeScale: Double
    let tickInterval: Double

    var secondsPerTick: Double { (timeScale.finiteNonNegative * tickInterval.finiteNonNegative).cappedNonNegative(86_400) }
    var metersPerTick: Double { (speedMetersPerSecond.finiteNonNegative * secondsPerTick).cappedNonNegative(1_000_000) }

    static let standard = SimulationConfig(speedMetersPerSecond: 14, timeScale: 4, tickInterval: 0.25)
    static let uiTestingFast = SimulationConfig(speedMetersPerSecond: 14, timeScale: 40, tickInterval: 0.25)
}

struct RideQuote: Equatable, Sendable {
    let destination: Place
    let route: RoutePath
    let baseFare: Double
    let discountPercent: Int
    var minimumFare: Double = FarePolicy.standard.minimumFare
    var category: VehicleCategory = .comfort
    var spokenFare: Double? = nil

    var originalFare: Double {
        originalFare(for: category)
    }

    var fare: Double {
        fare(for: category)
    }

    func originalFare(for category: VehicleCategory) -> Double {
        category.price(fromComfort: baseFare)
    }

    func fare(for category: VehicleCategory) -> Double {
        PriceDiscount.apply(
            originalFare(for: category),
            percent: discountPercent(for: category),
            minimumFare: category.price(fromComfort: minimumFare)
        )
    }

    func with(category: VehicleCategory) -> RideQuote {
        var copy = self
        if category != self.category {
            copy.spokenFare = nil
        }
        copy.category = category
        return copy
    }

    func lockingSpokenFare() -> RideQuote {
        var copy = self
        copy.spokenFare = fare
        return copy
    }

    func finalFare(destinationID: String, routeChanged: Bool, recalculated: Double) -> Double {
        let fallback = max(recalculated.roundedMoney, category.price(fromComfort: minimumFare))
        guard let spokenFare, !routeChanged, destination.id == destinationID,
              spokenFare.isFinite, spokenFare >= 0,
              abs(spokenFare - fare) < 0.005 else {
            return fallback
        }
        return spokenFare.roundedMoney
    }

    var appliedDiscountPercent: Int {
        discountPercent(for: category)
    }

    var hasDiscount: Bool {
        appliedDiscountPercent > 0
    }

    func discountPercent(for category: VehicleCategory) -> Int {
        category.isDiscountEligible ? min(max(discountPercent, 0), 100) : 0
    }

    func hasDiscount(for category: VehicleCategory) -> Bool {
        discountPercent(for: category) > 0
    }
}

struct MapState: Equatable {
    var user: Coordinate?
    var vehicle: Vehicle?
    var route: [Coordinate]
    var approachRoute: [Coordinate]
    var chase: ChaseCamera?
    var origin: Coordinate?
    var destination: Coordinate?
    var cameraTargets: [Coordinate]
    var cameraToken: Int
    var rescueVehicle: Vehicle? = nil
}

struct ChaseCamera: Equatable, Sendable {
    var coordinate: Coordinate
    var heading: Double
}
