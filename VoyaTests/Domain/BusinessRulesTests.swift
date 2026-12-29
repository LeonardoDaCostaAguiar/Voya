import XCTest
import SwiftUI
@testable import Voya

final class BusinessRulesTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        DateComponents(calendar: calendar, timeZone: calendar.timeZone, year: year, month: month, day: day, hour: 12).date!
    }

    private func trip(
        on day: Date,
        category: VehicleCategory = .comfort,
        status: TripStatus = .completed,
        price: Double = 20,
        saved: Double = 0
    ) -> TripSummary {
        var summary = makeSummary(price: price, endedAt: day, status: status)
        summary.category = category
        summary.savedAmount = saved
        return summary
    }

    func testSpeedProfileStaysBetweenFiftyAndEighty() {
        for second in 0..<600 {
            let value = SpeedProfile.kmh(at: Double(second) * 0.7)
            XCTAssertGreaterThanOrEqual(value, 50 - 0.000001)
            XCTAssertLessThanOrEqual(value, 80 + 0.000001)
        }
    }

    func testSpeedProfileReachesBothLimits() {
        let samples = stride(from: 0.0, through: SpeedProfile.periodSeconds, by: 0.25).map { SpeedProfile.kmh(at: $0) }
        XCTAssertEqual(samples.min() ?? 0, 50, accuracy: 0.05)
        XCTAssertEqual(samples.max() ?? 0, 80, accuracy: 0.05)
    }

    func testSpeedProfileStartsAtTheAverageAndRepeats() {
        XCTAssertEqual(SpeedProfile.kmh(at: 0), 65, accuracy: 0.0001)
        XCTAssertEqual(SpeedProfile.averageKmh, 65, accuracy: 0.0001)
        XCTAssertEqual(SpeedProfile.kmh(at: 7), SpeedProfile.kmh(at: 7 + SpeedProfile.periodSeconds), accuracy: 0.0001)
        XCTAssertEqual(SpeedProfile.kmh(at: -10), 65, accuracy: 0.0001)
        XCTAssertEqual(SpeedProfile.metersPerSecond(at: 3), SpeedProfile.kmh(at: 3) / 3.6, accuracy: 0.0001)
    }

    func testOnlyComfortIsDiscountEligible() {
        XCTAssertTrue(VehicleCategory.comfort.isDiscountEligible)
        XCTAssertFalse(VehicleCategory.aurora.isDiscountEligible)
    }

    func testQuoteNeverDiscountsAurora() {
        let place = Place(id: "p", title: "T", address: "A", coordinate: Coordinate(latitude: 0, longitude: 0))
        let route = RoutePath(points: [], distanceMeters: 1000, durationSeconds: 120)
        let quote = RideQuote(destination: place, route: route, baseFare: 20, discountPercent: 60)
        XCTAssertEqual(quote.discountPercent(for: .comfort), 60)
        XCTAssertEqual(quote.discountPercent(for: .aurora), 0)
        XCTAssertTrue(quote.hasDiscount(for: .comfort))
        XCTAssertFalse(quote.hasDiscount(for: .aurora))
        XCTAssertEqual(quote.fare(for: .comfort), 8, accuracy: 0.0001)
        XCTAssertEqual(quote.fare(for: .aurora), 26, accuracy: 0.0001)
        XCTAssertEqual(quote.with(category: .aurora).appliedDiscountPercent, 0)
        XCTAssertFalse(quote.with(category: .aurora).hasDiscount)
    }

    func testMonthlyUsageCoversTheLastSixMonthsIncludingEmptyOnes() throws {
        let now = date(2026, 11, 15)
        let trips = [
            trip(on: date(2026, 11, 2)),
            trip(on: date(2026, 11, 20)),
            trip(on: date(2026, 10, 5)),
            trip(on: date(2026, 6, 30)),
            trip(on: date(2026, 5, 31))
        ]
        let report = UsageReport.make(from: trips, now: now, calendar: calendar)
        XCTAssertEqual(report.monthly.count, 6)
        XCTAssertEqual(report.monthly.map(\.trips), [1, 0, 0, 0, 1, 2])
        XCTAssertEqual(calendar.component(.month, from: try XCTUnwrap(report.monthly.first).month), 6)
        XCTAssertEqual(calendar.component(.month, from: try XCTUnwrap(report.monthly.last).month), 11)
    }

    func testMonthlyUsageCrossesYearBoundaries() throws {
        let report = UsageReport.make(from: [trip(on: date(2026, 1, 10))], now: date(2026, 2, 3), calendar: calendar)
        XCTAssertEqual(report.monthly.count, 6)
        XCTAssertEqual(calendar.component(.year, from: try XCTUnwrap(report.monthly.first).month), 2025)
        XCTAssertEqual(report.monthly.map(\.trips), [0, 0, 0, 0, 1, 0])
    }

    func testCanceledTripsAreNotCountedAsRides() {
        let now = date(2026, 11, 15)
        let report = UsageReport.make(
            from: [trip(on: now), trip(on: now, status: .canceled, price: 8)],
            now: now,
            calendar: calendar
        )
        XCTAssertEqual(report.totalTrips, 1)
        XCTAssertEqual(report.monthly.last?.trips, 1)
        XCTAssertEqual(report.totalSpent, 28, accuracy: 0.0001)
    }

    func testCategorySharesArePercentagesOfRides() {
        let now = date(2026, 11, 15)
        let trips = [
            trip(on: now), trip(on: now), trip(on: now),
            trip(on: now, category: .aurora)
        ]
        let report = UsageReport.make(from: trips, now: now, calendar: calendar)
        let comfort = report.shares.first { $0.category == .comfort }
        let aurora = report.shares.first { $0.category == .aurora }
        XCTAssertEqual(comfort?.trips, 3)
        XCTAssertEqual(comfort?.percent ?? 0, 75, accuracy: 0.0001)
        XCTAssertEqual(aurora?.trips, 1)
        XCTAssertEqual(aurora?.percent ?? 0, 25, accuracy: 0.0001)
        XCTAssertEqual(report.shares.reduce(0) { $0 + $1.percent }, 100, accuracy: 0.0001)
    }

    func testEmptyUsageReport() {
        let report = UsageReport.make(from: [], now: date(2026, 11, 15), calendar: calendar)
        XCTAssertTrue(report.isEmpty)
        XCTAssertEqual(report.totalTrips, 0)
        XCTAssertEqual(report.shares.map(\.percent), [0, 0])
        XCTAssertEqual(report.monthly.map(\.trips), [0, 0, 0, 0, 0, 0])
    }

    func testUsageTotalsSumSpendingAndSavings() {
        let now = date(2026, 11, 15)
        let report = UsageReport.make(
            from: [trip(on: now, price: 30, saved: 10), trip(on: now, category: .aurora, price: 50), trip(on: now, status: .canceled, price: 8)],
            now: now,
            calendar: calendar
        )
        XCTAssertEqual(report.totalSpent, 88, accuracy: 0.0001)
        XCTAssertEqual(report.totalSaved, 10, accuracy: 0.0001)
    }

    func testSettingsDefaults() {
        let settings = AppSettings.ephemeral()
        XCTAssertEqual(settings.appearance, .system)
        XCTAssertEqual(settings.units, .metric)
        XCTAssertEqual(settings.preferredPayment, PaymentCatalog.voyaCard)
    }

    func testSettingsPersistAcrossInstances() {
        let suite = "voya.tests.settings.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = AppSettings(defaults: defaults)
        first.appearance = .dark
        first.units = .imperial
        first.preferredPaymentID = PaymentCatalog.visa.id
        let second = AppSettings(defaults: defaults)
        XCTAssertEqual(second.appearance, .dark)
        XCTAssertEqual(second.units, .imperial)
        XCTAssertEqual(second.preferredPayment, PaymentCatalog.visa)
    }

    func testUnknownSavedPaymentFallsBackToVoyaCard() {
        let settings = AppSettings.ephemeral()
        settings.preferredPaymentID = "pix"
        XCTAssertEqual(settings.preferredPayment, PaymentCatalog.voyaCard)
        XCTAssertEqual(PaymentCatalog.method(id: "unknown"), PaymentCatalog.voyaCard)
    }

    func testAppearanceModesMapToColorSchemes() {
        XCTAssertNil(AppearanceMode.system.colorScheme)
        XCTAssertEqual(AppearanceMode.light.colorScheme, .light)
        XCTAssertEqual(AppearanceMode.dark.colorScheme, .dark)
        XCTAssertEqual(AppearanceMode.allCases, [.system, .light, .dark])
        XCTAssertEqual(UnitSystem.allCases, [.metric, .imperial])
    }

    func testSettingsPublishChanges() {
        let settings = AppSettings.ephemeral()
        var notifications = 0
        let cancellable = settings.objectWillChange.sink { notifications += 1 }
        settings.units = .imperial
        settings.appearance = .light
        XCTAssertEqual(notifications, 2)
        cancellable.cancel()
    }
}
