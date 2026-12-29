import AppIntents
import Foundation

enum SiriVehicleCategory: String, AppEnum {
    case comfort
    case aurora

    static var typeDisplayRepresentation: TypeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("siri.category_title", table: "Localizable")
    )
    static var caseDisplayRepresentations: [SiriVehicleCategory: DisplayRepresentation] = [
        .comfort: DisplayRepresentation(title: "Comfort"),
        .aurora: DisplayRepresentation(title: "Aurora")
    ]

    var vehicleCategory: VehicleCategory {
        switch self {
        case .comfort: return .comfort
        case .aurora: return .aurora
        }
    }
}

struct RequestRideIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = LocalizedStringResource("siri.intent_title", table: "Localizable")
    static var description = IntentDescription(
        LocalizedStringResource("siri.intent_description", table: "Localizable")
    )
    static var openAppWhenRun: Bool = false
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(
        title: LocalizedStringResource("siri.destination_title", table: "Localizable"),
        requestValueDialog: IntentDialog(LocalizedStringResource("siri.destination_dialog", table: "Localizable"))
    )
    var destination: String

    @Parameter(
        title: LocalizedStringResource("siri.category_title", table: "Localizable"),
        default: .comfort
    )
    var category: SiriVehicleCategory

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await performOnMain()
    }

    @MainActor
    private func performOnMain() async throws -> some IntentResult & ProvidesDialog {
        let session = VoyaRideSession.shared
        let places: PlacesServicing = session.environment.usesStubs
            ? session.environment.places
            : MapKitPlacesService()
        let service = SiriRideService(
            viewModel: session.viewModel,
            places: places,
            simulation: session.environment.simulation
        )
        let prepared: SiriPreparedRide
        do {
            prepared = try await service.prepare(
                destinationQuery: destination,
                category: category.vehicleCategory
            ) { options in
                let labels = options.map { $0.fullText }
                let chosen = try await $destination.requestDisambiguation(
                    among: labels,
                    dialog: "\(L10n.siriDisambiguation.localized)"
                )
                guard let match = options.first(where: { $0.fullText == chosen }) else {
                    throw SiriRideError.destinationNotFound
                }
                return match
            }
        } catch let error as SiriRideError {
            return .result(dialog: "\(error.dialog)")
        }
        do {
            if #available(iOS 18, *) {
                try await requestConfirmation(
                    actionName: .order,
                    dialog: "\(prepared.confirmationDialog)"
                )
            } else {
                try await requestConfirmation()
            }
        } catch {
            service.cancel(prepared)
            throw error
        }
        do {
            let dialog = try await service.confirm(prepared)
            return .result(dialog: "\(dialog)")
        } catch let error as SiriRideError {
            return .result(dialog: "\(error.dialog)")
        }
    }
}

struct VoyaAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RequestRideIntent(),
            phrases: [
                "Peça um \(.applicationName)",
                "Peça um \(.applicationName) \(\.$category)",
                "Pede um \(.applicationName)",
                "Pede um \(.applicationName) \(\.$category)",
                "Pedir um \(.applicationName)",
                "Pedir um \(.applicationName) \(\.$category)",
                "Chame um \(.applicationName)",
                "Chame um \(.applicationName) \(\.$category)",
                "Chama um \(.applicationName)",
                "Chama um \(.applicationName) \(\.$category)",
                "Chamar um \(.applicationName)",
                "Chamar um \(.applicationName) \(\.$category)",
                "Quero um \(.applicationName)",
                "Quero um \(.applicationName) \(\.$category)",
                "Queria um \(.applicationName)",
                "Queria um \(.applicationName) \(\.$category)",
                "Solicita um \(.applicationName)",
                "Solicita um \(.applicationName) \(\.$category)",
                "Solicite um \(.applicationName)",
                "Solicite um \(.applicationName) \(\.$category)",
                "Solicito um \(.applicationName)",
                "Solicito um \(.applicationName) \(\.$category)",
                "Solicitar um \(.applicationName)",
                "Solicitar um \(.applicationName) \(\.$category)",
                "Preciso de um \(.applicationName)",
                "Preciso de um \(.applicationName) \(\.$category)",
                "Necessito de um \(.applicationName)",
                "Necessito de um \(.applicationName) \(\.$category)",
                "Manda um \(.applicationName)",
                "Manda um \(.applicationName) \(\.$category)",
                "Me pede um \(.applicationName)",
                "Me pede um \(.applicationName) \(\.$category)",
                "Me chama um \(.applicationName)",
                "Me chama um \(.applicationName) \(\.$category)",
                "Me solicita um \(.applicationName)",
                "Me solicita um \(.applicationName) \(\.$category)",
                "\(.applicationName) \(\.$category)",
                "Um \(.applicationName) \(\.$category)"
            ],
            shortTitle: LocalizedStringResource("siri.short_title", table: "Localizable"),
            systemImageName: "car.fill"
        )
    }
}
