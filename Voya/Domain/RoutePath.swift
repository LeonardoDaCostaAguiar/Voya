import Foundation

struct RoutePath: Equatable, Sendable {
    let points: [Coordinate]
    let distanceMeters: Double
    let durationSeconds: Double

    init(points: [Coordinate], distanceMeters: Double, durationSeconds: Double) {
        self.points = points
        self.distanceMeters = distanceMeters.cappedNonNegative(100_000_000)
        self.durationSeconds = durationSeconds.cappedNonNegative(100_000_000)
    }
}
