import Foundation

struct RouteTracker: Equatable {
    private(set) var points: [Coordinate]
    private let cumulative: [Double]
    let totalDistance: Double
    private(set) var traveled: Double = 0

    init(points: [Coordinate]) {
        let safe = points.isEmpty ? [Coordinate(latitude: 0, longitude: 0)] : points
        var running: [Double] = [0]
        for index in 1..<safe.count {
            running.append(running[index - 1] + safe[index - 1].distance(to: safe[index]))
        }
        self.points = safe
        self.cumulative = running
        self.totalDistance = running.last ?? 0
    }

    var remaining: Double { max(totalDistance - traveled, 0) }

    var isFinished: Bool { traveled >= totalDistance }

    var progress: Double {
        totalDistance > 0 ? min(max(traveled.finiteNonNegative / totalDistance, 0), 1) : 1
    }

    var position: Coordinate { sample().coordinate }

    var bearing: Double { sample().bearing }

    var remainingPoints: [Coordinate] {
        guard points.count > 1, totalDistance > 0 else { return points }
        return [position] + Array(points[(segmentIndex() + 1)...])
    }

    mutating func advance(by meters: Double) {
        traveled = min(max(traveled.finiteNonNegative + meters.finiteNonNegative, 0), totalDistance)
    }

    private func sample() -> (coordinate: Coordinate, bearing: Double) {
        sample(atTraveled: traveled)
    }

    func sample(atTraveled distance: Double) -> (coordinate: Coordinate, bearing: Double) {
        guard points.count > 1, totalDistance > 0 else {
            return (points[0], 0)
        }
        let clampedDistance = min(max(distance.finiteNonNegative, 0), totalDistance)
        let index = segmentIndex(forTraveled: clampedDistance)
        let start = points[index]
        let end = points[index + 1]
        let segment = cumulative[index + 1] - cumulative[index]
        let fraction = segment > 0 ? (clampedDistance - cumulative[index]) / segment : 0
        let clamped = min(max(fraction, 0), 1)
        let coordinate = Coordinate(
            latitude: start.latitude + (end.latitude - start.latitude) * clamped,
            longitude: start.longitude + (end.longitude - start.longitude) * clamped
        )
        return (coordinate, start.bearing(to: end))
    }

    func segmentBoundaryCrossed(from previousTraveled: Double) -> Coordinate? {
        guard points.count > 1, totalDistance > 0 else { return nil }
        for index in 1..<(points.count - 1) {
            let boundary = cumulative[index]
            if boundary > previousTraveled && boundary <= traveled {
                return points[index]
            }
        }
        return nil
    }

    private func segmentIndex() -> Int {
        segmentIndex(forTraveled: traveled)
    }

    private func segmentIndex(forTraveled distance: Double) -> Int {
        var low = 0
        var high = max(points.count - 2, 0)
        while low < high {
            let mid = (low + high + 1) / 2
            if cumulative[mid] < distance {
                low = mid
            } else {
                high = mid - 1
            }
        }
        return low
    }
}

struct MotionInterpolator: Equatable, Sendable {
    let from: Coordinate
    let to: Coordinate
    let control: Coordinate?
    let fromBearing: Double
    let toBearing: Double
    let duration: TimeInterval
    var route: RouteTracker?
    var fromTraveled: Double = 0
    var toTraveled: Double = 0

    init(from: Coordinate, to: Coordinate, control: Coordinate?, fromBearing: Double, toBearing: Double, duration: TimeInterval) {
        self.from = from
        self.to = to
        self.control = control
        self.fromBearing = fromBearing
        self.toBearing = toBearing
        self.duration = duration
        self.route = nil
    }

    init(route: RouteTracker, fromTraveled: Double, toTraveled: Double, fromBearing: Double, toBearing: Double, duration: TimeInterval) {
        self.from = route.sample(atTraveled: fromTraveled).coordinate
        self.to = route.sample(atTraveled: toTraveled).coordinate
        self.control = nil
        self.fromBearing = fromBearing
        self.toBearing = toBearing
        self.duration = duration
        self.route = route
        self.fromTraveled = fromTraveled
        self.toTraveled = toTraveled
    }

    static func shortestDelta(from: Double, to: Double) -> Double {
        guard from.isFinite, to.isFinite else { return 0 }
        var delta = (to - from).truncatingRemainder(dividingBy: 360)
        if delta > 180 { delta -= 360 }
        if delta < -180 { delta += 360 }
        return delta
    }

    static func normalizedBearing(_ degrees: Double) -> Double {
        guard degrees.isFinite else { return 0 }
        var value = degrees.truncatingRemainder(dividingBy: 360)
        if value < 0 { value += 360 }
        return value == 0 ? 0 : value
    }

    func interpolated(at elapsed: TimeInterval) -> (coordinate: Coordinate, bearing: Double) {
        let fraction = duration.isFinite && duration > 0 ? min(max(elapsed.finiteNonNegative / duration, 0), 1) : 1
        if let route {
            let distance = fromTraveled + (toTraveled - fromTraveled) * fraction
            return (route.sample(atTraveled: distance).coordinate, lerpedBearing(fraction: fraction))
        }
        if let control {
            let t = fraction
            let a = (1 - t) * (1 - t)
            let b = 2 * (1 - t) * t
            let c = t * t
            let coordinate = Coordinate(
                latitude: a * from.latitude + b * control.latitude + c * to.latitude,
                longitude: a * from.longitude + b * control.longitude + c * to.longitude
            )
            let dLat = 2 * (1 - t) * (control.latitude - from.latitude) + 2 * t * (to.latitude - control.latitude)
            let dLon = 2 * (1 - t) * (control.longitude - from.longitude) + 2 * t * (to.longitude - control.longitude)
            let tangent = Self.bearing(fromDeltaLatitude: dLat, deltaLongitude: dLon, latitude: from.latitude)
            return (coordinate, tangent ?? lerpedBearing(fraction: fraction))
        }
        let coordinate = Coordinate(
            latitude: from.latitude + (to.latitude - from.latitude) * fraction,
            longitude: from.longitude + (to.longitude - from.longitude) * fraction
        )
        return (coordinate, lerpedBearing(fraction: fraction))
    }

    private func lerpedBearing(fraction: Double) -> Double {
        Self.normalizedBearing(fromBearing + Self.shortestDelta(from: fromBearing, to: toBearing) * fraction)
    }

    private static func bearing(fromDeltaLatitude dLat: Double, deltaLongitude dLon: Double, latitude: Double) -> Double? {
        guard abs(dLat) > 1e-12 || abs(dLon) > 1e-12 else { return nil }
        let east = dLon * cos(latitude * .pi / 180)
        return normalizedBearing(atan2(east, dLat) * 180 / .pi)
    }
}
