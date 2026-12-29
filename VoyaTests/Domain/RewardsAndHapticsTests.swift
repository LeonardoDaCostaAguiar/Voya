import XCTest
@testable import Voya

final class RewardsAndHapticsTests: XCTestCase {
    func testCatalogHasTheRequestedSections() {
        XCTAssertEqual(RewardSection.allCases, [.electronics, .perfume, .coupons, .travel, .home, .sports])
        XCTAssertTrue(RewardSection.allCases.allSatisfy { !$0.items.isEmpty })
    }

    func testCatalogItemsHaveUniqueIdsAndNames() {
        let items = RewardCatalog.allItems
        XCTAssertGreaterThanOrEqual(items.count, 20)
        XCTAssertEqual(Set(items.map(\.id)).count, items.count)
        XCTAssertEqual(Set(items.map(\.name)).count, items.count)
        XCTAssertTrue(items.allSatisfy { !$0.name.isEmpty && !$0.icon.isEmpty })
    }

    func testEveryRewardIsExpensiveComparedWithWhatARideEarns() {
        let rideEarnings = PointsPolicy.points(for: 100)
        XCTAssertEqual(rideEarnings, 200)
        XCTAssertGreaterThanOrEqual(RewardCatalog.cheapestPoints, 50_000)
        XCTAssertTrue(RewardCatalog.allItems.allSatisfy { $0.points >= rideEarnings * 100 })
    }

    func testBigTicketItemsCostMillionsOfPoints() {
        let electronics = RewardSection.electronics.items
        XCTAssertGreaterThan(electronics.first { $0.id == "iphone" }?.points ?? 0, 1_000_000)
        XCTAssertGreaterThan(electronics.first { $0.id == "macbook" }?.points ?? 0, 1_000_000)
        XCTAssertGreaterThan(RewardSection.travel.items.first { $0.id == "flight" }?.points ?? 0, 1_000_000)
    }

    func testAffordabilityAndMissingPoints() {
        let item = RewardItem(id: "x", verbatimName: "X", localizedName: nil, points: 1_000, icon: "star")
        XCTAssertFalse(item.isAffordable(with: 999))
        XCTAssertTrue(item.isAffordable(with: 1_000))
        XCTAssertEqual(item.missingPoints(for: 400), 600)
        XCTAssertEqual(item.missingPoints(for: 5_000), 0)
    }

    func testLocalizedAndVerbatimNames() throws {
        let path = try XCTUnwrap(Bundle.main.path(forResource: AppLanguage.portugueseBrazil.rawValue, ofType: "lproj"))
        let bundle = try XCTUnwrap(Bundle(path: path))
        let coupon = try XCTUnwrap(RewardCatalog.allItems.first { $0.id == "coupon-rides" })
        XCTAssertEqual(coupon.localizedName?.localized(in: bundle), "Cupom de R$ 50 em corridas Voya")
        let phone = try XCTUnwrap(RewardCatalog.allItems.first { $0.id == "iphone" })
        XCTAssertEqual(phone.name, "iPhone 16 Pro 256 GB")
    }

    func testHapticsAreEnabledByDefaultAndPersist() {
        let suite = "voya.tests.haptics.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = AppSettings(defaults: defaults)
        XCTAssertTrue(first.hapticsEnabled)
        first.hapticsEnabled = false
        XCTAssertFalse(AppSettings(defaults: defaults).hapticsEnabled)
        first.hapticsEnabled = true
        XCTAssertTrue(AppSettings(defaults: defaults).hapticsEnabled)
    }

    func testHapticsSettingPublishesChanges() {
        let settings = AppSettings.ephemeral()
        var notifications = 0
        let cancellable = settings.objectWillChange.sink { notifications += 1 }
        settings.hapticsEnabled = false
        XCTAssertEqual(notifications, 1)
        cancellable.cancel()
    }

    func testNoopHapticsAcceptsEveryKind() {
        let haptics = NoopHaptics()
        for kind in [HapticKind.selection, .light, .medium, .heavy, .success, .warning, .error] {
            haptics.play(kind)
        }
    }

    func testCategoriesExposeMapSprites() {
        XCTAssertEqual(VehicleCategory.comfort.mapSpriteName, "TopCarComfort")
        XCTAssertEqual(VehicleCategory.aurora.mapSpriteName, "TopCarAurora")
        XCTAssertEqual(TopDownCarView.spriteAspect, 380.0 / 860.0, accuracy: 0.001)
        XCTAssertLessThan(TopDownCarView.chaseLength, 38)
        XCTAssertEqual(VehicleCategory.comfort.panelImageAspect, 576.0 / 191.0, accuracy: 0.001)
        XCTAssertEqual(VehicleCategory.aurora.panelImageAspect, 576.0 / 180.0, accuracy: 0.001)
        XCTAssertEqual(VehicleCategory.comfort.photoAspect, 1707.0 / 913.0, accuracy: 0.001)
        XCTAssertEqual(VehicleCategory.aurora.photoAspect, 1836.0 / 970.0, accuracy: 0.001)
    }

    func testChaseCameraIsComparable() {
        let a = ChaseCamera(coordinate: Coordinate(latitude: 1, longitude: 2), heading: 90)
        XCTAssertEqual(a, ChaseCamera(coordinate: Coordinate(latitude: 1, longitude: 2), heading: 90))
        XCTAssertNotEqual(a, ChaseCamera(coordinate: Coordinate(latitude: 1, longitude: 2), heading: 91))
    }
}
