import Foundation

struct Vehicle: Equatable, Identifiable, Sendable {
    let code: String
    var model: String
    var coordinate: Coordinate
    var bearing: Double
    var category: VehicleCategory = .comfort

    var id: String { code }
}
