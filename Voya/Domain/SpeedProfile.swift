import Foundation

enum SpeedProfile {
    static let minimumKmh = 50.0
    static let maximumKmh = 80.0
    static let periodSeconds = 36.0

    static var averageKmh: Double {
        (minimumKmh + maximumKmh) / 2
    }

    static var averageMetersPerSecond: Double {
        averageKmh / 3.6
    }

    static func kmh(at elapsedSeconds: Double) -> Double {
        guard elapsedSeconds.isFinite else { return averageKmh }
        let amplitude = (maximumKmh - minimumKmh) / 2
        let phase = 2 * Double.pi * elapsedSeconds.cappedNonNegative(1_000_000) / periodSeconds
        return averageKmh + amplitude * sin(phase)
    }

    static func metersPerSecond(at elapsedSeconds: Double) -> Double {
        kmh(at: elapsedSeconds) / 3.6
    }
}
