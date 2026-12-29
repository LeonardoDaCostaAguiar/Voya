import Foundation
import MapKit

enum VoyaError: Error, Equatable {
    case network
    case noRoute
    case noResults
    case locationDenied
    case locationUnavailable
    case saveFailed
    case unknown

    var message: L10n {
        switch self {
        case .network: return .errorNetwork
        case .noRoute: return .errorNoRoute
        case .noResults: return .errorNoResults
        case .locationDenied: return .errorLocationDenied
        case .locationUnavailable: return .errorLocationUnavailable
        case .saveFailed: return .errorSaveFailed
        case .unknown: return .errorGeneric
        }
    }

    static func classified(_ error: Error) -> VoyaError {
        if let voyaError = error as? VoyaError {
            return voyaError
        }
        if error is URLError {
            return .network
        }
        if let mapError = error as? MKError {
            return from(mapError: mapError)
        }
        return .unknown
    }

    static func message(for error: Error) -> L10n {
        classified(error).message
    }

    static func from(mapError error: MKError) -> VoyaError {
        switch error.code {
        case .directionsNotFound:
            return .noRoute
        case .placemarkNotFound:
            return .noResults
        case .serverFailure, .loadingThrottled, .decodingFailed:
            return .network
        default:
            return .unknown
        }
    }
}
