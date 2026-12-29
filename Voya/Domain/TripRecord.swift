import Foundation
import SwiftData

@Model
final class TripRecord {
    @Attribute(.unique) var id: UUID
    var originAddress: String
    var destinationName: String
    var destinationAddress: String
    var originLatitude: Double
    var originLongitude: Double
    var destinationLatitude: Double
    var destinationLongitude: Double
    var distanceMeters: Double
    var durationSeconds: Double
    var price: Double
    var startedAt: Date
    var endedAt: Date
    var statusRaw: String
    var vehicleCode: String
    var reportedProblem: Bool
    var routeChanged: Bool
    var categoryRaw: String = VehicleCategory.comfort.rawValue
    var paymentTitle: String = ""
    var pointsEarned: Int = 0
    var savedAmount: Double = 0
    var liked: Bool?

    init(summary: TripSummary) {
        let summary = summary.sanitized
        id = summary.id
        originAddress = summary.originAddress
        destinationName = summary.destinationName
        destinationAddress = summary.destinationAddress
        originLatitude = summary.origin.latitude
        originLongitude = summary.origin.longitude
        destinationLatitude = summary.destination.latitude
        destinationLongitude = summary.destination.longitude
        distanceMeters = summary.distanceMeters
        durationSeconds = summary.durationSeconds
        price = summary.price
        startedAt = summary.startedAt
        endedAt = summary.endedAt
        statusRaw = summary.status.rawValue
        vehicleCode = summary.vehicleCode
        reportedProblem = summary.reportedProblem
        routeChanged = summary.routeChanged
        categoryRaw = summary.category.rawValue
        paymentTitle = summary.paymentTitle
        pointsEarned = summary.pointsEarned
        savedAmount = summary.savedAmount
        liked = summary.liked
    }

    func apply(_ summary: TripSummary) {
        let summary = summary.sanitized
        originAddress = summary.originAddress
        destinationName = summary.destinationName
        destinationAddress = summary.destinationAddress
        originLatitude = summary.origin.latitude
        originLongitude = summary.origin.longitude
        destinationLatitude = summary.destination.latitude
        destinationLongitude = summary.destination.longitude
        distanceMeters = summary.distanceMeters
        durationSeconds = summary.durationSeconds
        price = summary.price
        startedAt = summary.startedAt
        endedAt = summary.endedAt
        statusRaw = summary.status.rawValue
        vehicleCode = summary.vehicleCode
        reportedProblem = summary.reportedProblem
        routeChanged = summary.routeChanged
        categoryRaw = summary.category.rawValue
        paymentTitle = summary.paymentTitle
        pointsEarned = summary.pointsEarned
        savedAmount = summary.savedAmount
        liked = summary.liked
    }

    var summary: TripSummary {
        TripSummary(
            id: id,
            originAddress: originAddress,
            destinationName: destinationName,
            destinationAddress: destinationAddress,
            origin: Coordinate(latitude: originLatitude, longitude: originLongitude),
            destination: Coordinate(latitude: destinationLatitude, longitude: destinationLongitude),
            distanceMeters: distanceMeters,
            durationSeconds: durationSeconds,
            price: price,
            startedAt: startedAt,
            endedAt: endedAt,
            status: TripStatus(rawValue: statusRaw) ?? .completed,
            vehicleCode: vehicleCode,
            reportedProblem: reportedProblem,
            routeChanged: routeChanged,
            category: VehicleCategory(rawValue: categoryRaw) ?? .comfort,
            paymentTitle: paymentTitle,
            pointsEarned: pointsEarned,
            savedAmount: savedAmount,
            liked: liked
        )
    }
}
