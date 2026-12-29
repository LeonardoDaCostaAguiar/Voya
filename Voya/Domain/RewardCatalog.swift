import Foundation

struct RewardItem: Identifiable, Equatable, Sendable {
    let id: String
    let verbatimName: String?
    let localizedName: L10n?
    let points: Int
    let icon: String

    var name: String {
        verbatimName ?? localizedName?.localized ?? id
    }

    func missingPoints(for balance: Int) -> Int {
        max(max(points, 0) - max(balance, 0), 0)
    }

    func isAffordable(with balance: Int) -> Bool {
        max(balance, 0) >= max(points, 0)
    }
}

enum RewardSection: String, CaseIterable, Identifiable, Sendable {
    case electronics
    case perfume
    case coupons
    case travel
    case home
    case sports

    var id: String { rawValue }

    var title: L10n {
        switch self {
        case .electronics: return .rewardsSectionElectronics
        case .perfume: return .rewardsSectionPerfume
        case .coupons: return .rewardsSectionCoupons
        case .travel: return .rewardsSectionTravel
        case .home: return .rewardsSectionHome
        case .sports: return .rewardsSectionSports
        }
    }

    var items: [RewardItem] {
        RewardCatalog.items(in: self)
    }
}

enum RewardCatalog {
    private static func item(_ id: String, _ name: String, _ points: Int, _ icon: String) -> RewardItem {
        RewardItem(id: id, verbatimName: name, localizedName: nil, points: points, icon: icon)
    }

    private static func item(_ id: String, _ name: L10n, _ points: Int, _ icon: String) -> RewardItem {
        RewardItem(id: id, verbatimName: nil, localizedName: name, points: points, icon: icon)
    }

    static func items(in section: RewardSection) -> [RewardItem] {
        switch section {
        case .electronics:
            return [
                item("iphone", "iPhone 16 Pro 256 GB", 1_850_000, "iphone"),
                item("macbook", "MacBook Air 13\u{201D} M3", 2_100_000, "laptopcomputer"),
                item("airpods", "AirPods Pro", 420_000, "airpodspro"),
                item("watch", "Apple Watch Series 10", 690_000, "applewatch"),
                item("playstation", "PlayStation 5", 880_000, "gamecontroller.fill"),
                item("tv", "Smart TV 55\u{201D} 4K", 780_000, "tv")
            ]
        case .perfume:
            return [
                item("chanel", "Chanel N\u{00B0}5 100 ml", 520_000, "drop.fill"),
                item("sauvage", "Dior Sauvage 100 ml", 410_000, "drop.fill"),
                item("goodgirl", "Carolina Herrera Good Girl 80 ml", 390_000, "drop.fill"),
                item("gio", "Acqua di Giò", 160_000, "gift.fill")
            ]
        case .coupons:
            return [
                item("coupon-rides", .rewardCouponRides, 60_000, "ticket.fill"),
                item("coupon-delivery", .rewardCouponDelivery, 120_000, "bag.fill"),
                item("streaming", .rewardStreaming, 150_000, "play.rectangle.fill"),
                item("fuel", .rewardFuel, 190_000, "fuelpump.fill"),
                item("car-wash", .rewardCarWash, 90_000, "sparkles")
            ]
        case .travel:
            return [
                item("hotel", .rewardHotel, 980_000, "bed.double.fill"),
                item("cinema", .rewardCinema, 70_000, "film.fill"),
                item("flight", .rewardFlight, 1_400_000, "airplane")
            ]
        case .home:
            return [
                item("airfryer", "Air Fryer 5 L", 310_000, "frying.pan.fill"),
                item("coffee", .rewardCoffee, 280_000, "cup.and.saucer.fill"),
                item("vacuum", .rewardVacuum, 760_000, "fan.fill")
            ]
        case .sports:
            return [
                item("shoes", .rewardShoes, 450_000, "figure.run"),
                item("bike", .rewardBike, 1_200_000, "bicycle")
            ]
        }
    }

    static var allItems: [RewardItem] {
        RewardSection.allCases.flatMap { $0.items }
    }

    static var cheapestPoints: Int {
        allItems.map(\.points).min() ?? 0
    }
}
