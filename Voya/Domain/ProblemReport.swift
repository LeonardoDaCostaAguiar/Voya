import Foundation

enum ProblemCategory: String, CaseIterable, Identifiable, Sendable {
    case access
    case location
    case cabin
    case safety

    var id: String { rawValue }

    var title: L10n {
        switch self {
        case .access: return .problemCategoryAccess
        case .location: return .problemCategoryLocation
        case .cabin: return .problemCategoryCabin
        case .safety: return .problemCategorySafety
        }
    }

    var issues: [ProblemIssue] {
        ProblemIssue.allCases.filter { $0.category == self }
    }
}

enum ProblemIssue: String, CaseIterable, Identifiable, Sendable {
    case doorNotUnlocked
    case doorOperation
    case appOffline
    case stoppedFar
    case unsafeStop
    case cannotFindVehicle
    case dirtyInterior
    case forgottenItem
    case cabinClimate
    case vehicleMoved
    case unsafeStreet

    var id: String { rawValue }

    var category: ProblemCategory {
        switch self {
        case .doorNotUnlocked, .doorOperation, .appOffline: return .access
        case .stoppedFar, .unsafeStop, .cannotFindVehicle: return .location
        case .dirtyInterior, .forgottenItem, .cabinClimate: return .cabin
        case .vehicleMoved, .unsafeStreet: return .safety
        }
    }

    var title: L10n {
        switch self {
        case .doorNotUnlocked: return .problemDoorNotUnlocked
        case .doorOperation: return .problemDoorOperation
        case .appOffline: return .problemAppOffline
        case .stoppedFar: return .problemStoppedFar
        case .unsafeStop: return .problemUnsafeStop
        case .cannotFindVehicle: return .problemCannotFindVehicle
        case .dirtyInterior: return .problemDirtyInterior
        case .forgottenItem: return .problemForgottenItem
        case .cabinClimate: return .problemCabinClimate
        case .vehicleMoved: return .problemVehicleMoved
        case .unsafeStreet: return .problemUnsafeStreet
        }
    }

    var detail: L10n {
        switch self {
        case .doorNotUnlocked: return .problemDoorNotUnlockedDetail
        case .doorOperation: return .problemDoorOperationDetail
        case .appOffline: return .problemAppOfflineDetail
        case .stoppedFar: return .problemStoppedFarDetail
        case .unsafeStop: return .problemUnsafeStopDetail
        case .cannotFindVehicle: return .problemCannotFindVehicleDetail
        case .dirtyInterior: return .problemDirtyInteriorDetail
        case .forgottenItem: return .problemForgottenItemDetail
        case .cabinClimate: return .problemCabinClimateDetail
        case .vehicleMoved: return .problemVehicleMovedDetail
        case .unsafeStreet: return .problemUnsafeStreetDetail
        }
    }
}
