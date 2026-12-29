import Foundation

enum PaymentKind: String, Hashable, Sendable {
    case voyaCard
    case creditCard
}

struct PaymentMethod: Identifiable, Hashable, Sendable {
    let id: String
    let kind: PaymentKind
    let brand: String
    let lastFour: String

    var earnsPoints: Bool {
        kind == .voyaCard
    }

    var displayName: String {
        switch kind {
        case .voyaCard: return L10n.paymentVoyaCardName.localized
        case .creditCard: return brand
        }
    }

    var kindDescription: String {
        switch kind {
        case .voyaCard: return L10n.paymentVoyaBenefit.localized
        case .creditCard: return L10n.paymentCreditCard.localized
        }
    }

    var maskedNumber: String {
        "\u{2022}\u{2022}\u{2022}\u{2022} \(lastFour)"
    }

    var summaryTitle: String {
        "\(displayName) \(maskedNumber)"
    }
}

enum PaymentCatalog {
    static let voyaCard = PaymentMethod(id: "voya-card", kind: .voyaCard, brand: "Voya", lastFour: "4821")
    static let visa = PaymentMethod(id: "credit-visa-4242", kind: .creditCard, brand: "Visa", lastFour: "4242")
    static let mastercard = PaymentMethod(id: "credit-mastercard-8812", kind: .creditCard, brand: "Mastercard", lastFour: "8812")

    static let methods: [PaymentMethod] = [voyaCard, visa, mastercard]

    static func method(id: String) -> PaymentMethod {
        methods.first { $0.id == id } ?? voyaCard
    }
}

enum PointsPolicy {
    static let pointsPerReal = 2

    static func points(for price: Double) -> Int {
        let wholeReais = min(price.moneySanitized.rounded(.down), FarePolicy.maximumFare)
        return Int(wholeReais) * pointsPerReal
    }
}
