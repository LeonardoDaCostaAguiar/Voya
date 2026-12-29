import Foundation

protocol FareCalculating {
    var minimumFare: Double { get }
    func fare(distanceMeters: Double, durationSeconds: Double) -> Double
}

struct FareCalculator: FareCalculating {
    let policy: FarePolicy

    var minimumFare: Double {
        policy.minimumFare.moneySanitized
    }

    func fare(distanceMeters: Double, durationSeconds: Double) -> Double {
        let distancePart = distanceMeters.cappedNonNegative(100_000_000) / 1000 * policy.perKilometer.finiteNonNegative
        let timePart = durationSeconds.cappedNonNegative(100_000_000) / 60 * policy.perMinute.finiteNonNegative
        let variable: Double
        switch policy.mode {
        case .distance:
            variable = distancePart
        case .time:
            variable = timePart
        case .higher:
            variable = max(distancePart, timePart)
        }
        let total = (policy.baseFare.finiteNonNegative + variable.finiteNonNegative).roundedMoney
        return max(policy.minimumFare.moneySanitized, total)
    }
}

protocol DiscountProviding {
    func nextPercent() -> Int
}

struct RandomDiscountProvider: DiscountProviding {
    static let range = 10...60
    static let defaultChance = 50

    let chance: Int
    let random: (ClosedRange<Int>) -> Int

    init(
        chance: Int = RandomDiscountProvider.defaultChance,
        random: @escaping (ClosedRange<Int>) -> Int = { Int.random(in: $0) }
    ) {
        self.chance = min(max(chance, 0), 100)
        self.random = random
    }

    func nextPercent() -> Int {
        guard random(1...100) <= chance else { return 0 }
        let value = random(Self.range)
        return min(max(value, Self.range.lowerBound), Self.range.upperBound)
    }
}

enum PriceDiscount {
    static func apply(_ fare: Double, percent: Int, minimumFare: Double = 0) -> Double {
        let clamped = Double(min(max(percent, 0), 100))
        let discounted = (fare.moneySanitized * (100 - clamped) / 100).roundedMoney
        return max(minimumFare.moneySanitized, discounted)
    }
}
