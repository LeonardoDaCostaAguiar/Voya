import ActivityKit
import Foundation

enum TripActivityPhase: String, Codable, Hashable, Sendable {
    case approaching
    case arrived
    case inTrip
    case paused
    case rescue
    case completed
}

struct TripActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var phase: TripActivityPhase
        var statusText: String
        var destinationTitle: String
        var destinationAddress: String
        var progress: Double
        var estimatedArrival: Date

        var percent: Int {
            let safe = progress.isNaN ? 0 : min(max(progress, 0), 1)
            return Int((safe * 100).rounded())
        }

        var showsProgressPercent: Bool {
            phase == .inTrip || phase == .paused || phase == .rescue || phase == .completed
        }
    }

    var categoryTitle: String
    var arrivalLabel: String
    var topCarImageName: String
}
