import Foundation

enum TripStatus: String, Codable, CaseIterable, Hashable, Sendable {
    case completed
    case emergencyStopped
    case canceled
}

struct TripSummary: Equatable, Hashable, Identifiable, Sendable {
    let id: UUID
    let originAddress: String
    let destinationName: String
    let destinationAddress: String
    let origin: Coordinate
    let destination: Coordinate
    let distanceMeters: Double
    let durationSeconds: Double
    let price: Double
    let startedAt: Date
    let endedAt: Date
    let status: TripStatus
    let vehicleCode: String
    let reportedProblem: Bool
    let routeChanged: Bool
    var category: VehicleCategory
    var paymentTitle: String
    var pointsEarned: Int
    var savedAmount: Double
    var liked: Bool?

    init(
        id: UUID,
        originAddress: String,
        destinationName: String,
        destinationAddress: String,
        origin: Coordinate,
        destination: Coordinate,
        distanceMeters: Double,
        durationSeconds: Double,
        price: Double,
        startedAt: Date,
        endedAt: Date,
        status: TripStatus,
        vehicleCode: String,
        reportedProblem: Bool,
        routeChanged: Bool,
        category: VehicleCategory = .comfort,
        paymentTitle: String = "",
        pointsEarned: Int = 0,
        savedAmount: Double = 0,
        liked: Bool? = nil
    ) {
        self.id = id
        self.originAddress = originAddress
        self.destinationName = destinationName
        self.destinationAddress = destinationAddress
        self.origin = origin
        self.destination = destination
        self.distanceMeters = distanceMeters.cappedNonNegative(100_000_000)
        self.durationSeconds = durationSeconds.cappedNonNegative(100_000_000)
        self.price = price.roundedMoney
        self.startedAt = Self.sanitizedDate(startedAt)
        self.endedAt = max(Self.sanitizedDate(endedAt), Self.sanitizedDate(startedAt))
        self.status = status
        self.vehicleCode = vehicleCode
        self.reportedProblem = reportedProblem
        self.routeChanged = routeChanged
        self.category = category
        self.paymentTitle = paymentTitle
        self.pointsEarned = max(pointsEarned, 0)
        self.savedAmount = savedAmount.roundedMoney
        self.liked = liked
    }

    var sanitized: TripSummary {
        TripSummary(
            id: id,
            originAddress: originAddress,
            destinationName: destinationName,
            destinationAddress: destinationAddress,
            origin: origin,
            destination: destination,
            distanceMeters: distanceMeters,
            durationSeconds: durationSeconds,
            price: price,
            startedAt: startedAt,
            endedAt: endedAt,
            status: status,
            vehicleCode: vehicleCode,
            reportedProblem: reportedProblem,
            routeChanged: routeChanged,
            category: category,
            paymentTitle: paymentTitle,
            pointsEarned: pointsEarned,
            savedAmount: savedAmount,
            liked: liked
        )
    }

    private static func sanitizedDate(_ date: Date) -> Date {
        date.timeIntervalSince1970.isFinite ? date : Date(timeIntervalSince1970: 0)
    }
}
