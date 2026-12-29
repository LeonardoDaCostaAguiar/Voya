import Foundation

enum EmergencyStage: Equatable, Sendable {
    case stopping
    case assistance
}

enum EmergencyNature: String, CaseIterable, Identifiable, Sendable {
    case medicalOrSafety
    case vehicleDanger
    case cabinDiscomfort

    var id: String { rawValue }

    var title: L10n {
        switch self {
        case .medicalOrSafety: return .emergencyNatureMedical
        case .vehicleDanger: return .emergencyNatureVehicle
        case .cabinDiscomfort: return .emergencyNatureCabin
        }
    }

    var detail: L10n {
        switch self {
        case .medicalOrSafety: return .emergencyNatureMedicalDetail
        case .vehicleDanger: return .emergencyNatureVehicleDetail
        case .cabinDiscomfort: return .emergencyNatureCabinDetail
        }
    }

    var icon: String {
        switch self {
        case .medicalOrSafety: return "cross.case.fill"
        case .vehicleDanger: return "car.side.rear.and.collision.and.car.side.front"
        case .cabinDiscomfort: return "person.fill.questionmark"
        }
    }

}
