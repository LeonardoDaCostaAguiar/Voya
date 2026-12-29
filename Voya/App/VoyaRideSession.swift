import Foundation

@MainActor
final class VoyaRideSession {
    static let shared = VoyaRideSession()

    let environment: AppEnvironment
    let viewModel: RideViewModel

    private init() {
        let environment = (try? AppEnvironment.current()) ?? AppEnvironment.fallback()
        self.environment = environment
        self.viewModel = environment.makeRideViewModel()
    }
}
