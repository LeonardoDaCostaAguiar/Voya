import Foundation
import SwiftData

@MainActor
struct AppEnvironment {
    let usesStubs: Bool
    let location: LocationProviding
    let places: PlacesServicing
    let geocoder: GeocodingServicing
    let directions: DirectionsServicing
    let dispatcher: VehicleDispatching
    let fareCalculator: FareCalculating
    let discounts: DiscountProviding
    let points: PointsStoring
    let settings: AppSettings
    let liveActivity: TripLiveActivityManaging
    let haptics: HapticFeedbackProviding
    let arrivalNotifier: ArrivalNotifying
    let ticks: TickSource
    let trips: TripRepository
    let container: ModelContainer?
    let simulation: SimulationConfig

    static func live() throws -> AppEnvironment {
        let container = try PersistenceController.makeContainer(inMemory: false)
        let settings = AppSettings()
        return AppEnvironment(
            usesStubs: false,
            location: CoreLocationService(),
            places: MapKitPlacesService(),
            geocoder: AppleGeocodingService(),
            directions: MapKitDirectionsService(),
            dispatcher: VehicleDispatcher(),
            fareCalculator: FareCalculator(policy: .standard),
            discounts: RandomDiscountProvider(),
            points: UserDefaultsPointsStore(),
            settings: settings,
            liveActivity: ActivityKitTripLiveActivity(),
            haptics: SystemHaptics(settings: settings),
            arrivalNotifier: SystemArrivalNotifier(),
            ticks: ClockTickSource(),
            trips: SwiftDataTripRepository(context: container.mainContext),
            container: container,
            simulation: .standard
        )
    }

    static func stubbed(
        ticks: TickSource = ClockTickSource(),
        discounts: DiscountProviding = StubDiscountProvider(percent: 0),
        simulation: SimulationConfig = .uiTestingFast
    ) throws -> AppEnvironment {
        let container = try PersistenceController.makeContainer(inMemory: true)
        return AppEnvironment(
            usesStubs: true,
            location: FixedLocationService.paulista,
            places: StubPlacesService(),
            geocoder: StubGeocodingService(),
            directions: StraightLineDirectionsService(),
            dispatcher: StubVehicleDispatcher(),
            fareCalculator: FareCalculator(policy: .standard),
            discounts: discounts,
            points: InMemoryPointsStore(),
            settings: AppSettings.ephemeral(),
            liveActivity: NoopTripLiveActivity(),
            haptics: NoopHaptics(),
            arrivalNotifier: NoopArrivalNotifier(),
            ticks: ticks,
            trips: SwiftDataTripRepository(context: container.mainContext),
            container: container,
            simulation: simulation
        )
    }

    static func current() throws -> AppEnvironment {
        let info = ProcessInfo.processInfo
        let isUITesting = info.arguments.contains("-uitesting")
        let isUnitTesting = info.environment["XCTestConfigurationFilePath"] != nil
        guard isUITesting || isUnitTesting else { return try live() }
        let slow = info.arguments.contains("-slow-simulation")
        var discounts: DiscountProviding = StubDiscountProvider(percent: 0)
        if let index = info.arguments.firstIndex(of: "-discount-percent"),
           info.arguments.indices.contains(index + 1),
           let percent = Int(info.arguments[index + 1]) {
            discounts = StubDiscountProvider(percent: percent)
        }
        return try stubbed(discounts: discounts, simulation: slow ? .standard : .uiTestingFast)
    }

    static func fallback() -> AppEnvironment {
        let settings = AppSettings()
        return AppEnvironment(
            usesStubs: false,
            location: CoreLocationService(),
            places: MapKitPlacesService(),
            geocoder: AppleGeocodingService(),
            directions: MapKitDirectionsService(),
            dispatcher: VehicleDispatcher(),
            fareCalculator: FareCalculator(policy: .standard),
            discounts: RandomDiscountProvider(),
            points: UserDefaultsPointsStore(),
            settings: settings,
            liveActivity: ActivityKitTripLiveActivity(),
            haptics: SystemHaptics(settings: settings),
            arrivalNotifier: SystemArrivalNotifier(),
            ticks: ClockTickSource(),
            trips: MemoryTripRepository(),
            container: nil,
            simulation: .standard
        )
    }

    func makeRideViewModel() -> RideViewModel {
        RideViewModel(
            location: location,
            geocoder: geocoder,
            places: places,
            directions: directions,
            dispatcher: dispatcher,
            fareCalculator: fareCalculator,
            discounts: discounts,
            ticks: ticks,
            trips: trips,
            points: points,
            settings: settings,
            liveActivity: liveActivity,
            haptics: haptics,
            arrivalNotifier: arrivalNotifier,
            simulation: simulation
        )
    }
}
