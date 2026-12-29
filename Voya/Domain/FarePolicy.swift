import Foundation

extension Double {
    var finiteNonNegative: Double {
        isFinite ? max(self, 0) : 0
    }

    func cappedNonNegative(_ limit: Double) -> Double {
        isNaN ? 0 : min(max(self, 0), max(limit, 0))
    }

    var moneySanitized: Double {
        cappedNonNegative(FarePolicy.maximumFare)
    }

    var roundedMoney: Double {
        (moneySanitized * 100).rounded() / 100
    }
}

enum FareMode: String, Codable, Sendable {
    case distance
    case time
    case higher
}

struct FarePolicy: Equatable, Sendable {
    static let maximumFare = 1_000_000.0

    let baseFare: Double
    let perKilometer: Double
    let perMinute: Double
    let minimumFare: Double
    let mode: FareMode

    init(baseFare: Double, perKilometer: Double, perMinute: Double, minimumFare: Double, mode: FareMode) {
        self.baseFare = baseFare.moneySanitized
        self.perKilometer = perKilometer.finiteNonNegative
        self.perMinute = perMinute.finiteNonNegative
        self.minimumFare = minimumFare.moneySanitized
        self.mode = mode
    }

    static let standard = FarePolicy(
        baseFare: 3.5,
        perKilometer: 2.4,
        perMinute: 0.45,
        minimumFare: 8,
        mode: .higher
    )
}
