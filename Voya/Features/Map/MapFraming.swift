import Foundation
import MapKit
import SwiftUI

struct MapFrame: Equatable {
    let center: Coordinate
    let latitudeDelta: Double
    let longitudeDelta: Double

    var region: MKCoordinateRegion {
        MKCoordinateRegion(
            center: center.clCoordinate,
            span: MKCoordinateSpan(latitudeDelta: latitudeDelta, longitudeDelta: longitudeDelta)
        )
    }
}

struct MapInsets: Equatable {
    static let fallbackTop = 0.28
    static let fallbackBottom = 0.4
    static let margin = 14.0

    var top: Double = 0
    var bottom: Double = 0

    func fractions(forHeight height: Double) -> (top: Double, bottom: Double) {
        guard height > 0, top > 0 || bottom > 0 else {
            return (Self.fallbackTop, Self.fallbackBottom)
        }
        let topFraction = (top + Self.margin) / height
        let bottomFraction = (bottom + Self.margin) / height
        let total = topFraction + bottomFraction
        let limit = 0.8
        guard total > limit else { return (topFraction, bottomFraction) }
        let scale = limit / total
        return (topFraction * scale, bottomFraction * scale)
    }
}

enum MapFraming {
    static let minimumDelta = 0.006
    static let defaultAspectRatio = 390.0 / 844.0

    static func frame(
        for targets: [Coordinate],
        topInset: Double,
        bottomInset: Double,
        aspectRatio: Double = defaultAspectRatio
    ) -> MapFrame? {
        guard !targets.isEmpty else { return nil }
        let latitudes = targets.map(\.latitude)
        let longitudes = targets.map(\.longitude)
        guard
            let minLatitude = latitudes.min(), let maxLatitude = latitudes.max(),
            let minLongitude = longitudes.min(), let maxLongitude = longitudes.max()
        else {
            return nil
        }
        let visible = max(1 - topInset - bottomInset, 0.2)
        var latitudeSpan = max((maxLatitude - minLatitude) * 1.25 / visible, minimumDelta)
        var longitudeSpan = max((maxLongitude - minLongitude) * 1.35, minimumDelta)
        let midLatitude = (minLatitude + maxLatitude) / 2
        let cosine = max(cos(midLatitude * .pi / 180), 0.2)
        let aspect = aspectRatio > 0 ? aspectRatio : Self.defaultAspectRatio
        if longitudeSpan * cosine / latitudeSpan < aspect {
            longitudeSpan = latitudeSpan * aspect / cosine
        } else {
            latitudeSpan = longitudeSpan * cosine / aspect
        }
        let visibleCenter = (topInset + (1 - bottomInset)) / 2
        let centerLatitude = midLatitude + (visibleCenter - 0.5) * latitudeSpan
        let centerLongitude = (minLongitude + maxLongitude) / 2
        return MapFrame(
            center: Coordinate(latitude: centerLatitude, longitude: centerLongitude),
            latitudeDelta: latitudeSpan,
            longitudeDelta: longitudeSpan
        )
    }
}

enum ChaseFraming {
    static let baseBehindMeters = 120.0
    static let referenceBottomFraction = 0.35
    static let metersPerBottomFraction = 700.0
    static let maximumBehindMeters = 420.0

    static func behindMeters(bottomInset: Double, height: Double) -> Double {
        guard height > 0, bottomInset > 0 else { return baseBehindMeters }
        let bottomFraction = min(max(bottomInset / height, 0), 0.85)
        let extra = max(bottomFraction - referenceBottomFraction, 0) * metersPerBottomFraction
        return min(baseBehindMeters + extra, maximumBehindMeters)
    }
}

enum CarPinScale {
    static let minimumLength: Double = 37.8
    static let maximumLength: Double = 92.4
    static let referenceDelta: Double = 0.004
    static let referenceLength: Double = 69.3
    static let exponent: Double = 0.35

    static func length(forLatitudeDelta delta: Double) -> Double {
        guard delta > 0 else { return maximumLength }
        let scaled = referenceLength * pow(referenceDelta / delta, exponent)
        return min(max(scaled, minimumLength), maximumLength)
    }
}

enum MapAppearance {
    static let importantCategories: [MKPointOfInterestCategory] = [
        .airport,
        .aquarium,
        .fireStation,
        .hospital,
        .library,
        .museum,
        .nationalPark,
        .park,
        .police,
        .postOffice,
        .publicTransport,
        .school,
        .stadium,
        .theater,
        .university,
        .zoo
    ]

    static var chaseStyle: MapStyle {
        .standard(
            elevation: .realistic,
            emphasis: .muted,
            pointsOfInterest: .including(importantCategories),
            showsTraffic: false
        )
    }

    static var style: MapStyle {
        .standard(
            elevation: .flat,
            emphasis: .muted,
            pointsOfInterest: .including(importantCategories),
            showsTraffic: false
        )
    }
}
