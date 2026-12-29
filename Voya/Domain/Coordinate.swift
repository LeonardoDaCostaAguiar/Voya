import Foundation

struct Coordinate: Equatable, Hashable, Codable, Sendable {
    let latitude: Double
    let longitude: Double

    init(latitude: Double, longitude: Double) {
        self.latitude = Self.sanitizedLatitude(latitude)
        self.longitude = Self.sanitizedLongitude(longitude)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            latitude: try container.decode(Double.self, forKey: .latitude),
            longitude: try container.decode(Double.self, forKey: .longitude)
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(latitude, forKey: .latitude)
        try container.encode(longitude, forKey: .longitude)
    }

    private enum CodingKeys: String, CodingKey {
        case latitude
        case longitude
    }

    private static func sanitizedLatitude(_ value: Double) -> Double {
        guard !value.isNaN else { return 0 }
        let clamped = min(max(value, -90), 90)
        return clamped == 0 ? 0 : clamped
    }

    private static func sanitizedLongitude(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        var remainder = (value + 180).truncatingRemainder(dividingBy: 360)
        if remainder <= 0 {
            remainder += 360
        }
        let wrapped = remainder - 180
        return wrapped == 0 ? 0 : wrapped
    }
}

extension Coordinate {
    static let earthRadius: Double = 6_371_000

    var queryValue: String {
        String(format: "%.6f,%.6f", locale: Locale(identifier: "en_US_POSIX"), latitude, longitude)
    }

    func distance(to other: Coordinate) -> Double {
        let lat1 = latitude.radians
        let lat2 = other.latitude.radians
        let deltaLat = (other.latitude - latitude).radians
        let deltaLon = (other.longitude - longitude).radians
        let a = sin(deltaLat / 2) * sin(deltaLat / 2)
            + cos(lat1) * cos(lat2) * sin(deltaLon / 2) * sin(deltaLon / 2)
        let clamped = min(1, max(0, a))
        return 2 * Coordinate.earthRadius * atan2(sqrt(clamped), sqrt(1 - clamped))
    }

    func bearing(to other: Coordinate) -> Double {
        let lat1 = latitude.radians
        let lat2 = other.latitude.radians
        let deltaLon = (other.longitude - longitude).radians
        let y = sin(deltaLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(deltaLon)
        let degrees = atan2(y, x).degrees
        return (degrees + 360).truncatingRemainder(dividingBy: 360)
    }

    func offset(distanceMeters: Double, bearingDegrees: Double) -> Coordinate {
        let angular = distanceMeters.cappedNonNegative(Coordinate.earthRadius * .pi) / Coordinate.earthRadius
        let theta = bearingDegrees.isFinite ? bearingDegrees.radians : 0
        let lat1 = latitude.radians
        let lon1 = longitude.radians
        let sine = sin(lat1) * cos(angular) + cos(lat1) * sin(angular) * cos(theta)
        let lat2 = asin(min(max(sine, -1), 1))
        let lon2 = lon1 + atan2(
            sin(theta) * sin(angular) * cos(lat1),
            cos(angular) - sin(lat1) * sin(lat2)
        )
        return Coordinate(latitude: lat2.degrees, longitude: lon2.degrees)
    }
}

private extension Double {
    var radians: Double { self * .pi / 180 }
    var degrees: Double { self * 180 / .pi }
}
