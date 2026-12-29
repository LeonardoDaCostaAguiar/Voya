import Foundation
import Combine

final class AppSettings: ObservableObject {
    enum Keys {
        static let appearance = "voya.settings.appearance"
        static let units = "voya.settings.units"
        static let payment = "voya.settings.payment"
        static let haptics = "voya.settings.haptics"
    }

    @Published var appearance: AppearanceMode {
        didSet { defaults.set(appearance.rawValue, forKey: Keys.appearance) }
    }

    @Published var units: UnitSystem {
        didSet { defaults.set(units.rawValue, forKey: Keys.units) }
    }

    @Published var preferredPaymentID: String {
        didSet { defaults.set(preferredPaymentID, forKey: Keys.payment) }
    }

    @Published var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.haptics) }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        appearance = defaults.string(forKey: Keys.appearance).flatMap(AppearanceMode.init(rawValue:)) ?? .system
        units = defaults.string(forKey: Keys.units).flatMap(UnitSystem.init(rawValue:)) ?? .metric
        preferredPaymentID = defaults.string(forKey: Keys.payment) ?? PaymentCatalog.voyaCard.id
        hapticsEnabled = defaults.object(forKey: Keys.haptics) as? Bool ?? true
    }

    var preferredPayment: PaymentMethod {
        PaymentCatalog.method(id: preferredPaymentID)
    }

    static func ephemeral() -> AppSettings {
        let name = "voya.settings.\(UUID().uuidString)"
        return AppSettings(defaults: UserDefaults(suiteName: name) ?? .standard)
    }
}
