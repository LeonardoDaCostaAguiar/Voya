import Foundation

enum VehicleCategory: String, CaseIterable, Identifiable, Hashable, Codable, Sendable {
    case comfort
    case aurora

    static let auroraSurcharge = 0.30

    var id: String { rawValue }

    var title: String {
        switch self {
        case .comfort: return "Voya Comfort"
        case .aurora: return "Voya Aurora"
        }
    }

    var subtitle: L10n {
        switch self {
        case .comfort: return .categoryComfortSubtitle
        case .aurora: return .categoryAuroraSubtitle
        }
    }

    var imageName: String {
        switch self {
        case .comfort: return "CarComfort"
        case .aurora: return "CarAurora"
        }
    }

    var mapSpriteName: String {
        switch self {
        case .comfort: return "TopCarComfort"
        case .aurora: return "TopCarAurora"
        }
    }

    var panelImageName: String {
        switch self {
        case .comfort: return "CarSideComfort"
        case .aurora: return "CarSideAurora"
        }
    }

    var panelImageAspect: Double {
        switch self {
        case .comfort: return 576.0 / 191.0
        case .aurora: return 576.0 / 180.0
        }
    }

    var photoAspect: Double {
        switch self {
        case .comfort: return 1707.0 / 913.0
        case .aurora: return 1836.0 / 970.0
        }
    }

    var rearSpriteName: String {
        switch self {
        case .comfort: return "CarRear3D"
        case .aurora: return "CarRearAurora3D"
        }
    }

    var priceMultiplier: Double {
        switch self {
        case .comfort: return 1
        case .aurora: return 1 + Self.auroraSurcharge
        }
    }

    var isDiscountEligible: Bool {
        self == .comfort
    }

    func price(fromComfort fare: Double) -> Double {
        (fare.moneySanitized * priceMultiplier).roundedMoney
    }
}
