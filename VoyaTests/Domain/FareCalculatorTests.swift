import XCTest
import UIKit
@testable import Voya

final class FareCalculatorTests: XCTestCase {
    private func calculator(mode: FareMode, minimum: Double = 0) -> FareCalculator {
        FareCalculator(policy: FarePolicy(baseFare: 3, perKilometer: 2, perMinute: 0.5, minimumFare: minimum, mode: mode))
    }

    func testDistanceMode() {
        XCTAssertEqual(calculator(mode: .distance).fare(distanceMeters: 5000, durationSeconds: 60), 13, accuracy: 0.001)
    }

    func testTimeMode() {
        XCTAssertEqual(calculator(mode: .time).fare(distanceMeters: 5000, durationSeconds: 1200), 13, accuracy: 0.001)
    }

    func testHigherModePicksGreaterComponent() {
        let sut = calculator(mode: .higher)
        XCTAssertEqual(sut.fare(distanceMeters: 5000, durationSeconds: 60), 13, accuracy: 0.001)
        XCTAssertEqual(sut.fare(distanceMeters: 1000, durationSeconds: 2400), 23, accuracy: 0.001)
    }

    func testMinimumFareApplies() {
        XCTAssertEqual(calculator(mode: .distance, minimum: 8).fare(distanceMeters: 500, durationSeconds: 60), 8, accuracy: 0.001)
    }

    func testRoundsToCents() {
        let sut = FareCalculator(policy: FarePolicy(baseFare: 0, perKilometer: 2.4, perMinute: 0, minimumFare: 0, mode: .distance))
        XCTAssertEqual(sut.fare(distanceMeters: 1234, durationSeconds: 0), 2.96, accuracy: 0.0001)
    }

    func testNegativeInputsAreIgnored() {
        XCTAssertEqual(calculator(mode: .higher).fare(distanceMeters: -10, durationSeconds: -10), 3, accuracy: 0.001)
    }

    func testStandardPolicyValues() {
        let policy = FarePolicy.standard
        XCTAssertEqual(policy.baseFare, 3.5)
        XCTAssertEqual(policy.perKilometer, 2.4)
        XCTAssertEqual(policy.perMinute, 0.45)
        XCTAssertEqual(policy.minimumFare, 8)
        XCTAssertEqual(policy.mode, .higher)
    }

    func testFareIsMonotonic() {
        let sut = FareCalculator(policy: .standard)
        var previous = 0.0
        for meters in stride(from: 0.0, through: 20_000, by: 500) {
            let value = sut.fare(distanceMeters: meters, durationSeconds: meters / 10)
            XCTAssertGreaterThanOrEqual(value, previous)
            previous = value
        }
    }

    func testDiscountIsEitherAbsentOrWithinRange() {
        XCTAssertEqual(RandomDiscountProvider.range, 10...60)
        for _ in 0..<500 {
            let value = RandomDiscountProvider().nextPercent()
            XCTAssertTrue(value == 0 || (10...60).contains(value), "\(value)")
        }
    }

    func testSomeRidesGetNoDiscountAndSomeDo() {
        let values = (0..<500).map { _ in RandomDiscountProvider().nextPercent() }
        XCTAssertTrue(values.contains(0))
        XCTAssertTrue(values.contains { $0 > 0 })
    }

    func testRollAboveChanceMeansNoDiscount() {
        let provider = RandomDiscountProvider(chance: 40, random: { $0 == 1...100 ? 41 : 30 })
        XCTAssertEqual(provider.nextPercent(), 0)
    }

    func testRollWithinChanceAppliesDrawnPercent() {
        let provider = RandomDiscountProvider(chance: 40, random: { $0 == 1...100 ? 40 : 37 })
        XCTAssertEqual(provider.nextPercent(), 37)
    }

    func testChanceExtremes() {
        XCTAssertEqual(RandomDiscountProvider(chance: 0, random: { $0 == 1...100 ? 1 : 30 }).nextPercent(), 0)
        XCTAssertEqual(RandomDiscountProvider(chance: 100, random: { $0 == 1...100 ? 100 : 30 }).nextPercent(), 30)
        XCTAssertEqual(RandomDiscountProvider(chance: 500, random: { $0 == 1...100 ? 100 : 30 }).nextPercent(), 30)
    }

    func testDiscountProviderClampsOutOfRangeValues() {
        XCTAssertEqual(RandomDiscountProvider(chance: 100, random: { $0 == 1...100 ? 1 : 5 }).nextPercent(), 10)
        XCTAssertEqual(RandomDiscountProvider(chance: 100, random: { $0 == 1...100 ? 1 : 90 }).nextPercent(), 60)
        XCTAssertEqual(RandomDiscountProvider(chance: 100, random: { $0 == 1...100 ? 1 : $0.lowerBound }).nextPercent(), 10)
        XCTAssertEqual(RandomDiscountProvider(chance: 100, random: { $0 == 1...100 ? 1 : $0.upperBound }).nextPercent(), 60)
    }

    func testMinimumFareIsExposed() {
        XCTAssertEqual(calculator(mode: .higher, minimum: 8).minimumFare, 8)
    }

    func testPriceDiscountApplication() {
        XCTAssertEqual(PriceDiscount.apply(100, percent: 10), 90, accuracy: 0.0001)
        XCTAssertEqual(PriceDiscount.apply(100, percent: 60), 40, accuracy: 0.0001)
        XCTAssertEqual(PriceDiscount.apply(33.33, percent: 15), 28.33, accuracy: 0.0001)
        XCTAssertEqual(PriceDiscount.apply(50, percent: 0), 50, accuracy: 0.0001)
        XCTAssertEqual(PriceDiscount.apply(50, percent: -5), 50, accuracy: 0.0001)
        XCTAssertEqual(PriceDiscount.apply(50, percent: 150), 0, accuracy: 0.0001)
    }

    func testDiscountNeverBreaksMinimumFare() {
        XCTAssertEqual(PriceDiscount.apply(10, percent: 20, minimumFare: 8), 8, accuracy: 0.0001)
        XCTAssertEqual(PriceDiscount.apply(10, percent: 21, minimumFare: 8), 8, accuracy: 0.0001)
        XCTAssertEqual(PriceDiscount.apply(10, percent: 19, minimumFare: 8), 8.1, accuracy: 0.0001)
        XCTAssertEqual(PriceDiscount.apply(10, percent: 0, minimumFare: 8), 10, accuracy: 0.0001)
        XCTAssertEqual(PriceDiscount.apply(8, percent: 0, minimumFare: 8), 8, accuracy: 0.0001)
        XCTAssertEqual(PriceDiscount.apply(8, percent: 60, minimumFare: 8), 8, accuracy: 0.0001)
        XCTAssertEqual(PriceDiscount.apply(20, percent: 60, minimumFare: 8), 8, accuracy: 0.0001)
        XCTAssertEqual(PriceDiscount.apply(20, percent: 50, minimumFare: 8), 10, accuracy: 0.0001)
    }

    func testQuoteFareRespectsCategoryMinimumFare() {
        let place = Place(id: "p", title: "T", address: "A", coordinate: Coordinate(latitude: 0, longitude: 0))
        let route = RoutePath(points: [], distanceMeters: 1000, durationSeconds: 120)
        let quote = RideQuote(destination: place, route: route, baseFare: 10, discountPercent: 60)
        XCTAssertEqual(quote.fare(for: .comfort), 8, accuracy: 0.0001)
        XCTAssertEqual(quote.fare(for: .aurora), 13, accuracy: 0.0001)
        let exact = RideQuote(destination: place, route: route, baseFare: 8, discountPercent: 10)
        XCTAssertEqual(exact.fare, 8, accuracy: 0.0001)
        let above = RideQuote(destination: place, route: route, baseFare: 20, discountPercent: 25)
        XCTAssertEqual(above.fare, 15, accuracy: 0.0001)
    }

    func testQuoteExposesDiscountedFare() {
        let place = Place(id: "p", title: "T", address: "A", coordinate: Coordinate(latitude: 0, longitude: 0))
        let route = RoutePath(points: [], distanceMeters: 1000, durationSeconds: 120)
        let discounted = RideQuote(destination: place, route: route, baseFare: 20, discountPercent: 25)
        XCTAssertEqual(discounted.fare, 15, accuracy: 0.0001)
        XCTAssertTrue(discounted.hasDiscount)
        let plain = RideQuote(destination: place, route: route, baseFare: 20, discountPercent: 0)
        XCTAssertEqual(plain.fare, 20, accuracy: 0.0001)
        XCTAssertFalse(plain.hasDiscount)
    }

    func testAuroraIsThirtyPercentMoreExpensiveThanComfort() {
        XCTAssertEqual(VehicleCategory.auroraSurcharge, 0.30)
        XCTAssertEqual(VehicleCategory.comfort.price(fromComfort: 20), 20, accuracy: 0.0001)
        XCTAssertEqual(VehicleCategory.aurora.price(fromComfort: 20), 26, accuracy: 0.0001)
        XCTAssertEqual(VehicleCategory.aurora.price(fromComfort: 8), 10.4, accuracy: 0.0001)
        XCTAssertEqual(VehicleCategory.aurora.price(fromComfort: 33.33), 43.33, accuracy: 0.0001)
    }

    func testQuoteDiscountAppliesOnlyToComfortCategory() {
        let place = Place(id: "p", title: "T", address: "A", coordinate: Coordinate(latitude: 0, longitude: 0))
        let route = RoutePath(points: [], distanceMeters: 1000, durationSeconds: 120)
        let quote = RideQuote(destination: place, route: route, baseFare: 20, discountPercent: 50)
        XCTAssertEqual(quote.fare(for: .comfort), 10, accuracy: 0.0001)
        XCTAssertEqual(quote.fare(for: .aurora), 26, accuracy: 0.0001)
        XCTAssertEqual(quote.originalFare(for: .aurora), 26, accuracy: 0.0001)
        XCTAssertEqual(quote.fare, quote.fare(for: .comfort), accuracy: 0.0001)
        let aurora = quote.with(category: .aurora)
        XCTAssertEqual(aurora.fare, 26, accuracy: 0.0001)
        XCTAssertEqual(aurora.originalFare, 26, accuracy: 0.0001)
        XCTAssertEqual(aurora.category, .aurora)
    }

    func testCategoriesExposeTitlesAndImages() {
        XCTAssertEqual(VehicleCategory.allCases, [.comfort, .aurora])
        XCTAssertEqual(VehicleCategory.comfort.title, "Voya Comfort")
        XCTAssertEqual(VehicleCategory.aurora.title, "Voya Aurora")
        XCTAssertEqual(VehicleCategory.comfort.imageName, "CarComfort")
        XCTAssertEqual(VehicleCategory.aurora.imageName, "CarAurora")
        XCTAssertEqual(VehicleCategory.comfort.panelImageName, "CarSideComfort")
        XCTAssertEqual(VehicleCategory.aurora.panelImageName, "CarSideAurora")
        XCTAssertEqual(VehicleCategory.comfort.rearSpriteName, "CarRear3D")
        XCTAssertEqual(VehicleCategory.aurora.rearSpriteName, "CarRearAurora3D")
    }

    func testRearSpritesAreDistinctTransparentImagesWithMatchingDimensions() throws {
        let comfort = try XCTUnwrap(UIImage(named: VehicleCategory.comfort.rearSpriteName))
        let aurora = try XCTUnwrap(UIImage(named: VehicleCategory.aurora.rearSpriteName))
        let comfortImage = try XCTUnwrap(comfort.cgImage)
        let auroraImage = try XCTUnwrap(aurora.cgImage)
        XCTAssertNotEqual(comfort.pngData(), aurora.pngData())
        XCTAssertEqual(comfortImage.width, auroraImage.width)
        XCTAssertEqual(comfortImage.height, auroraImage.height)
        XCTAssertNotEqual(comfortImage.alphaInfo, .none)
        XCTAssertNotEqual(auroraImage.alphaInfo, .none)
        XCTAssertEqual(CGFloat(comfortImage.width) / CGFloat(comfortImage.height), TopDownCarView.rearAspect, accuracy: 0.001)
    }

    func testOnlyCreditCardsAndVoyaCardAreAccepted() {
        XCTAssertEqual(PaymentCatalog.methods.first, PaymentCatalog.voyaCard)
        XCTAssertTrue(PaymentCatalog.methods.allSatisfy { $0.kind == .voyaCard || $0.kind == .creditCard })
        XCTAssertEqual(PaymentCatalog.methods.filter { $0.kind == .voyaCard }.count, 1)
        XCTAssertGreaterThanOrEqual(PaymentCatalog.methods.filter { $0.kind == .creditCard }.count, 1)
        XCTAssertEqual(Set(PaymentCatalog.methods.map(\.id)).count, PaymentCatalog.methods.count)
    }

    func testOnlyVoyaCardEarnsPoints() {
        XCTAssertTrue(PaymentCatalog.voyaCard.earnsPoints)
        XCTAssertFalse(PaymentCatalog.visa.earnsPoints)
        XCTAssertFalse(PaymentCatalog.mastercard.earnsPoints)
    }

    func testPaymentMethodMasking() {
        XCTAssertEqual(PaymentCatalog.visa.maskedNumber, "\u{2022}\u{2022}\u{2022}\u{2022} 4242")
        XCTAssertTrue(PaymentCatalog.visa.summaryTitle.hasPrefix("Visa"))
    }

    func testPointsPolicy() {
        XCTAssertEqual(PointsPolicy.points(for: 24.99), 48)
        XCTAssertEqual(PointsPolicy.points(for: 0.5), 0)
        XCTAssertEqual(PointsPolicy.points(for: -3), 0)
    }

    func testPointsStores() {
        let memory = InMemoryPointsStore(balance: 10)
        memory.add(5)
        memory.add(-4)
        memory.add(0)
        XCTAssertEqual(memory.balance, 15)
        let suite = "voya.tests.points.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let persisted = UserDefaultsPointsStore(defaults: defaults)
        XCTAssertEqual(persisted.balance, 0)
        persisted.add(30)
        persisted.add(12)
        XCTAssertEqual(UserDefaultsPointsStore(defaults: defaults).balance, 42)
    }
}
