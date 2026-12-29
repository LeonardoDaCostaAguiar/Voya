import XCTest
import SwiftData
@testable import Voya

@MainActor
final class DataSweepTests: XCTestCase {
    private func place(id: String = "destino") -> Place {
        Place(id: id, title: "Destino", address: "Rua A, 10", coordinate: Coordinate(latitude: -23.56, longitude: -46.65))
    }

    private func quote(
        baseFare: Double = 40,
        discountPercent: Int = 25,
        category: VehicleCategory = .comfort
    ) -> RideQuote {
        RideQuote(
            destination: place(),
            route: RoutePath(points: [], distanceMeters: 8000, durationSeconds: 1200),
            baseFare: baseFare,
            discountPercent: discountPercent,
            minimumFare: 8,
            category: category
        )
    }

    func testFareIgnoresNaNAndNegativeInputs() {
        let calculator = FareCalculator(policy: .standard)
        XCTAssertEqual(calculator.fare(distanceMeters: .nan, durationSeconds: .nan), 8, accuracy: 0.0001)
        XCTAssertEqual(calculator.fare(distanceMeters: -5000, durationSeconds: -600), 8, accuracy: 0.0001)
        XCTAssertTrue(calculator.fare(distanceMeters: .infinity, durationSeconds: .infinity).isFinite)
    }

    func testFarePolicySanitizesCorruptValues() {
        let policy = FarePolicy(baseFare: .nan, perKilometer: -2, perMinute: .infinity, minimumFare: -8, mode: .higher)
        XCTAssertEqual(policy.baseFare, 0)
        XCTAssertEqual(policy.perKilometer, 0)
        XCTAssertEqual(policy.perMinute, 0)
        XCTAssertEqual(policy.minimumFare, 0)
        XCTAssertEqual(FareCalculator(policy: policy).fare(distanceMeters: 5000, durationSeconds: 600), 0, accuracy: 0.0001)
    }

    func testDiscountSanitizesFareAndMinimum() {
        XCTAssertEqual(PriceDiscount.apply(.nan, percent: 50, minimumFare: 8), 8, accuracy: 0.0001)
        XCTAssertEqual(PriceDiscount.apply(-20, percent: 50, minimumFare: .nan), 0, accuracy: 0.0001)
        XCTAssertEqual(PriceDiscount.apply(.infinity, percent: 0), FarePolicy.maximumFare, accuracy: 0.0001)
        XCTAssertEqual(PriceDiscount.apply(20, percent: 100, minimumFare: 8), 8, accuracy: 0.0001)
    }

    func testCategoryPriceSanitizesFare() {
        XCTAssertEqual(VehicleCategory.aurora.price(fromComfort: .nan), 0, accuracy: 0.0001)
        XCTAssertEqual(VehicleCategory.comfort.price(fromComfort: -10), 0, accuracy: 0.0001)
        XCTAssertTrue(VehicleCategory.aurora.price(fromComfort: .infinity).isFinite)
    }

    func testQuoteDiscountPercentIsClamped() {
        XCTAssertEqual(quote(discountPercent: 150).discountPercent(for: .comfort), 100)
        XCTAssertEqual(quote(discountPercent: 150).fare, 8, accuracy: 0.0001)
        XCTAssertEqual(quote(discountPercent: -20).discountPercent(for: .comfort), 0)
        XCTAssertFalse(quote(discountPercent: -20).hasDiscount)
    }

    func testSpokenFareSurvivesOnlyForSameDestinationCategoryAndRoute() {
        let locked = quote().lockingSpokenFare()
        XCTAssertEqual(locked.spokenFare, 30)
        XCTAssertEqual(locked.finalFare(destinationID: "destino", routeChanged: false, recalculated: 55), 30, accuracy: 0.0001)
        XCTAssertEqual(locked.finalFare(destinationID: "outro", routeChanged: false, recalculated: 55), 55, accuracy: 0.0001)
        XCTAssertEqual(locked.finalFare(destinationID: "destino", routeChanged: true, recalculated: 55), 55, accuracy: 0.0001)
        XCTAssertNil(locked.with(category: .aurora).spokenFare)
        XCTAssertEqual(locked.with(category: .comfort).spokenFare, 30)
    }

    func testSpokenFareIsRejectedAfterDirectCategoryMutation() {
        var locked = quote().lockingSpokenFare()
        locked.category = .aurora
        XCTAssertEqual(locked.finalFare(destinationID: "destino", routeChanged: false, recalculated: 55), 55, accuracy: 0.0001)
    }

    func testFinalFareNeverDropsBelowCategoryMinimum() {
        let aurora = quote(baseFare: 8, discountPercent: 60, category: .aurora).lockingSpokenFare()
        XCTAssertEqual(aurora.spokenFare, 10.4)
        XCTAssertEqual(aurora.finalFare(destinationID: "outro", routeChanged: false, recalculated: .nan), 10.4, accuracy: 0.0001)
        var corrupt = quote().lockingSpokenFare()
        corrupt.spokenFare = .nan
        XCTAssertEqual(corrupt.finalFare(destinationID: "destino", routeChanged: false, recalculated: 55), 55, accuracy: 0.0001)
    }

    func testPointsPolicyHandlesExtremePrices() {
        XCTAssertEqual(PointsPolicy.points(for: .nan), 0)
        XCTAssertEqual(PointsPolicy.points(for: .infinity), 2_000_000)
        XCTAssertEqual(PointsPolicy.points(for: 1e30), 2_000_000)
        XCTAssertEqual(PointsPolicy.points(for: 8.99), 16)
    }

    func testPointsStoresClampNegativeAndSaturateOverflow() {
        let memory = InMemoryPointsStore(balance: -50)
        XCTAssertEqual(memory.balance, 0)
        memory.add(Int.max)
        memory.add(10)
        XCTAssertEqual(memory.balance, Int.max)
        let suite = "voya.tests.data-sweep.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(-120, forKey: UserDefaultsPointsStore.key)
        let persisted = UserDefaultsPointsStore(defaults: defaults)
        XCTAssertEqual(persisted.balance, 0)
        persisted.add(30)
        XCTAssertEqual(persisted.balance, 30)
    }

    func testRewardMissingPointsHandlesExtremeBalances() {
        let item = RewardItem(id: "x", verbatimName: "X", localizedName: nil, points: 1000, icon: "gift.fill")
        XCTAssertEqual(item.missingPoints(for: Int.min), 1000)
        XCTAssertEqual(item.missingPoints(for: -5), 1000)
        XCTAssertFalse(item.isAffordable(with: -5))
        XCTAssertTrue(item.isAffordable(with: Int.max))
    }

    func testFormattersHandleNonFiniteAndExtremeValues() {
        XCTAssertTrue(Formatters.currency(.nan, locale: Locale(identifier: "pt_BR")).contains("0,00"))
        XCTAssertEqual(Formatters.distance(.nan), "0 m")
        XCTAssertEqual(Formatters.distance(.infinity, locale: Locale(identifier: "en_US")), "100,000.0 km")
        XCTAssertEqual(Formatters.duration(.nan), "0 min")
        XCTAssertEqual(Formatters.duration(.infinity), "166666 h 40 min")
        XCTAssertEqual(Formatters.duration(60, minimumMinutes: -5), "1 min")
        XCTAssertEqual(Formatters.speed(.nan), "0 km/h")
        XCTAssertEqual(Formatters.speed(.infinity), "100000 km/h")
        XCTAssertEqual(Formatters.temperature(.nan), "0\u{00B0}C")
        XCTAssertEqual(Formatters.temperature(.infinity, units: .imperial), "1832\u{00B0}F")
        XCTAssertEqual(Formatters.percent(.nan), "0%")
        XCTAssertEqual(Formatters.percent(150), "100%")
        XCTAssertEqual(Formatters.percent(-20), "0%")
        XCTAssertEqual(Formatters.discount(-5), "-0%")
        XCTAssertEqual(Formatters.discount(150), "-100%")
    }

    func testCurrencyKeepsBRLInThreeLanguages() {
        let portuguese = Formatters.currency(12.5, locale: AppLanguage.portugueseBrazil.locale)
        let english = Formatters.currency(12.5, locale: Locale(identifier: "en_US"))
        let spanish = Formatters.currency(12.5, locale: Locale(identifier: "es_ES"))
        XCTAssertTrue(portuguese.contains("R$"), portuguese)
        XCTAssertTrue(portuguese.contains("12,50"), portuguese)
        XCTAssertTrue(english.contains("12.50"), english)
        XCTAssertTrue(english.contains("R$") || english.contains("BRL"), english)
        XCTAssertTrue(spanish.contains("12,50"), spanish)
        XCTAssertTrue(spanish.contains("R$") || spanish.contains("BRL"), spanish)
    }

    func testDateFormattersRespectExplicitTimeZone() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let instant = try XCTUnwrap(DateComponents(
            calendar: calendar,
            timeZone: calendar.timeZone,
            year: 2026, month: 1, day: 15, hour: 1, minute: 30
        ).date)
        let utc = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let saoPaulo = try XCTUnwrap(TimeZone(identifier: "America/Sao_Paulo"))
        let portuguese = Locale(identifier: "pt_BR")
        XCTAssertNotEqual(
            Formatters.time(instant, locale: portuguese, timeZone: utc),
            Formatters.time(instant, locale: portuguese, timeZone: saoPaulo)
        )
        XCTAssertNotEqual(
            Formatters.dateOnly(instant, locale: portuguese, timeZone: utc),
            Formatters.dateOnly(instant, locale: portuguese, timeZone: saoPaulo)
        )
        XCTAssertTrue(Formatters.dateTime(instant, locale: portuguese, timeZone: saoPaulo).contains("2026"))
    }

    func testCoordinateSanitizesInvalidValues() {
        XCTAssertEqual(Coordinate(latitude: .nan, longitude: .infinity), Coordinate(latitude: 0, longitude: 0))
        XCTAssertEqual(Coordinate(latitude: 120, longitude: 200), Coordinate(latitude: 90, longitude: -160))
        XCTAssertEqual(Coordinate(latitude: -120, longitude: -200), Coordinate(latitude: -90, longitude: 160))
        XCTAssertEqual(Coordinate(latitude: -0.0, longitude: -0.0).queryValue, "0.000000,0.000000")
        XCTAssertEqual(Coordinate(latitude: 0, longitude: 540).longitude, 180)
        XCTAssertEqual(Coordinate(latitude: 0, longitude: -180).longitude, 180)
    }

    func testCoordinateDecodingSanitizesInvalidValues() throws {
        let data = Data(#"{"latitude":120,"longitude":200}"#.utf8)
        let decoded = try JSONDecoder().decode(Coordinate.self, from: data)
        XCTAssertEqual(decoded, Coordinate(latitude: 90, longitude: -160))
    }

    func testCoordinateOffsetCrossesAntimeridianAndPolesSafely() {
        let east = Coordinate(latitude: 0, longitude: 179.9).offset(distanceMeters: 30_000, bearingDegrees: 90)
        XCTAssertLessThan(east.longitude, -179)
        let pole = Coordinate(latitude: 89.9, longitude: 0).offset(distanceMeters: 30_000, bearingDegrees: 0)
        XCTAssertLessThanOrEqual(pole.latitude, 90)
        XCTAssertTrue(pole.latitude.isFinite)
        XCTAssertEqual(
            Coordinate(latitude: 0, longitude: 179.9).distance(to: Coordinate(latitude: 0, longitude: -179.9)),
            22_239,
            accuracy: 100
        )
        let invalid = Coordinate(latitude: 0, longitude: 0).offset(distanceMeters: .nan, bearingDegrees: .infinity)
        XCTAssertEqual(invalid, Coordinate(latitude: 0, longitude: 0))
    }

    func testTripSummarySanitizesCorruptData() {
        let summary = TripSummary(
            id: UUID(),
            originAddress: "A",
            destinationName: "B",
            destinationAddress: "C",
            origin: Coordinate(latitude: 0, longitude: 0),
            destination: Coordinate(latitude: 0, longitude: 0),
            distanceMeters: .nan,
            durationSeconds: -10,
            price: .nan,
            startedAt: Date(timeIntervalSince1970: 2_000),
            endedAt: Date(timeIntervalSince1970: 1_000),
            status: .completed,
            vehicleCode: "VY-1",
            reportedProblem: false,
            routeChanged: false,
            pointsEarned: -40,
            savedAmount: -5
        )
        XCTAssertEqual(summary.distanceMeters, 0)
        XCTAssertEqual(summary.durationSeconds, 0)
        XCTAssertEqual(summary.price, 0)
        XCTAssertEqual(summary.endedAt, summary.startedAt)
        XCTAssertEqual(summary.pointsEarned, 0)
        XCTAssertEqual(summary.savedAmount, 0)
    }

    func testRepositorySaveIsIdempotentUpsert() throws {
        let container = try PersistenceController.makeContainer(inMemory: true)
        let repository = SwiftDataTripRepository(context: container.mainContext)
        let summary = makeSummary(price: 25)
        try repository.save(summary)
        var updated = summary
        updated.pointsEarned = 50
        updated.savedAmount = 5
        updated.liked = true
        try repository.save(updated)
        XCTAssertEqual(try repository.fetchAll(), [updated])
    }

    func testMemoryRepositorySaveIsIdempotentUpsert() throws {
        let repository = MemoryTripRepository()
        let summary = makeSummary(price: 25)
        try repository.save(summary)
        try repository.save(summary)
        XCTAssertEqual(try repository.fetchAll().count, 1)
    }

    func testRepositorySanitizesMutatedSummaryBeforePersisting() throws {
        let container = try PersistenceController.makeContainer(inMemory: true)
        let repository = SwiftDataTripRepository(context: container.mainContext)
        var summary = makeSummary(price: 25)
        summary.pointsEarned = -10
        summary.savedAmount = .nan
        try repository.save(summary)
        let fetched = try XCTUnwrap(try repository.fetchAll().first)
        XCTAssertEqual(fetched.pointsEarned, 0)
        XCTAssertEqual(fetched.savedAmount, 0)
    }

    func testRecordSummarySanitizesCorruptStoredFields() {
        let record = TripRecord(summary: makeSummary())
        record.price = .nan
        record.distanceMeters = -100
        record.pointsEarned = -3
        record.savedAmount = .infinity
        record.originLatitude = 120
        record.destinationLongitude = 200
        let summary = record.summary
        XCTAssertEqual(summary.price, 0)
        XCTAssertEqual(summary.distanceMeters, 0)
        XCTAssertEqual(summary.pointsEarned, 0)
        XCTAssertEqual(summary.savedAmount, FarePolicy.maximumFare)
        XCTAssertEqual(summary.origin.latitude, 90)
        XCTAssertEqual(summary.destination.longitude, -160)
    }

    func testRepositoryOrderingBreaksTiesDeterministically() throws {
        let repository = MemoryTripRepository()
        let ended = Date(timeIntervalSince1970: 10_000)
        let first = makeSummary(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, endedAt: ended)
        let second = makeSummary(id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!, endedAt: ended)
        try repository.save(second)
        try repository.save(first)
        XCTAssertEqual(try repository.fetchAll().map(\.id), [first.id, second.id])
        XCTAssertEqual(try repository.fetchAll().map(\.id), [first.id, second.id])
    }

    func testRepositoryDeleteAndFeedbackTolerateMissingTrip() throws {
        let container = try PersistenceController.makeContainer(inMemory: true)
        let repository = SwiftDataTripRepository(context: container.mainContext)
        try repository.delete(id: UUID())
        try repository.updateFeedback(id: UUID(), liked: true)
        try repository.deleteAll()
        XCTAssertTrue(try repository.fetchAll().isEmpty)
    }

    func testQuarantineMovesStoreAndSidecarFiles() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("voya-data-sweep-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = directory.appendingPathComponent("default.store")
        try Data("store".utf8).write(to: store)
        try Data("wal".utf8).write(to: URL(fileURLWithPath: store.path + "-wal"))
        let moved = PersistenceController.quarantineStore(at: store, timestamp: 1_700_000_000)
        XCTAssertEqual(moved, 2)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.path + ".corrupt-1700000000"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.path + "-wal.corrupt-1700000000"))
        XCTAssertEqual(PersistenceController.storeFileURLs(for: store).count, 3)
    }

    func testUsageReportHandlesInvalidMonthCountAndTotals() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertTrue(UsageReport.make(from: [], now: now, calendar: calendar, months: -3).monthly.isEmpty)
        XCTAssertEqual(UsageReport.make(from: [], now: now, calendar: calendar, months: 10_000).monthly.count, 60)
        var corrupt = makeSummary(price: 20, endedAt: now)
        corrupt.savedAmount = .nan
        let report = UsageReport.make(from: [corrupt], now: now, calendar: calendar)
        XCTAssertEqual(report.totalSpent, 20, accuracy: 0.0001)
        XCTAssertEqual(report.totalSaved, 0, accuracy: 0.0001)
    }

    func testUsageReportBucketsByCalendarTimeZone() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Sao_Paulo"))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let start = try XCTUnwrap(DateComponents(
            calendar: utc, timeZone: utc.timeZone,
            year: 2026, month: 2, day: 1, hour: 2, minute: 30
        ).date)
        let now = try XCTUnwrap(DateComponents(
            calendar: calendar, timeZone: calendar.timeZone,
            year: 2026, month: 2, day: 15, hour: 12
        ).date)
        let trip = makeSummary(endedAt: start.addingTimeInterval(900))
        let report = UsageReport.make(from: [trip], now: now, calendar: calendar)
        XCTAssertEqual(report.monthly.last?.trips, 0)
        XCTAssertEqual(report.monthly.dropLast().last?.trips, 1)
    }

    func testCatchUpStepsHandlesExtremeElapsed() {
        XCTAssertEqual(RideViewModel.catchUpSteps(elapsed: .infinity, tickInterval: 0.25), 1)
        XCTAssertEqual(RideViewModel.catchUpSteps(elapsed: .nan, tickInterval: 0.25), 1)
        XCTAssertEqual(RideViewModel.catchUpSteps(elapsed: -1e30, tickInterval: 0.25), 1)
        XCTAssertEqual(RideViewModel.catchUpSteps(elapsed: 1e30, tickInterval: 0.25), 480)
        XCTAssertEqual(RideViewModel.catchUpSteps(elapsed: 10, tickInterval: .nan), 1)
        XCTAssertEqual(RideViewModel.catchUpSteps(elapsed: 10, tickInterval: .infinity), 1)
    }

    func testSiriEstimateCapsExtremeValues() {
        XCTAssertEqual(SiriApproachEstimate.minutes(etaSeconds: 1e30), 999)
        XCTAssertEqual(SiriApproachEstimate.minutes(speedMetersPerSecond: 0.000001), 999)
        XCTAssertEqual(SiriApproachEstimate.minutes(speedMetersPerSecond: .infinity), 1)
    }

    func testRouteTrackerAndBearingHelpersHandleNonFiniteValues() {
        var tracker = RouteTracker(points: [
            Coordinate(latitude: 0, longitude: 0),
            Coordinate(latitude: 0, longitude: 0.01)
        ])
        tracker.advance(by: .nan)
        XCTAssertEqual(tracker.traveled, 0)
        tracker.advance(by: .infinity)
        XCTAssertEqual(tracker.traveled, 0)
        XCTAssertEqual(tracker.sample(atTraveled: .nan).coordinate, Coordinate(latitude: 0, longitude: 0))
        XCTAssertEqual(MotionInterpolator.shortestDelta(from: 0, to: .infinity), 0)
        XCTAssertEqual(MotionInterpolator.shortestDelta(from: 350, to: 10), 20, accuracy: 0.0001)
        XCTAssertEqual(MotionInterpolator.normalizedBearing(.nan), 0)
        XCTAssertEqual(MotionInterpolator.normalizedBearing(-90), 270)
        XCTAssertEqual(RideViewModel.smoothedBearing(current: .nan, target: .infinity), 0)
    }

    func testSpeedProfileAndActivityPercentHandleNonFiniteValues() {
        XCTAssertEqual(SpeedProfile.kmh(at: .nan), 65, accuracy: 0.0001)
        XCTAssertEqual(SpeedProfile.kmh(at: .infinity), 65, accuracy: 0.0001)
        let state = TripActivityAttributes.ContentState(
            phase: .inTrip,
            statusText: "x",
            destinationTitle: "y",
            destinationAddress: "z",
            progress: .nan,
            estimatedArrival: Date(timeIntervalSince1970: 0)
        )
        XCTAssertEqual(state.percent, 0)
    }

    func testVehicleDispatcherSanitizesRandomSource() {
        let dispatcher = VehicleDispatcher(minimumRadius: 5000, maximumRadius: 100) { _ in .infinity }
        let vehicle = dispatcher.dispatchVehicle(near: Coordinate(latitude: 0, longitude: 0))
        XCTAssertTrue(vehicle.code.hasPrefix("VY-"))
        XCTAssertTrue(vehicle.bearing.isFinite)
        let nanDispatcher = VehicleDispatcher { _ in .nan }
        let nanVehicle = nanDispatcher.dispatchVehicle(near: Coordinate(latitude: 0, longitude: 0))
        XCTAssertEqual(nanVehicle.code, "VY-1000")
        XCTAssertEqual(nanVehicle.coordinate, Coordinate(latitude: 0, longitude: 0))
    }

    private func bundle(for language: AppLanguage) throws -> Bundle {
        let path = try XCTUnwrap(Bundle.main.path(forResource: language.rawValue, ofType: "lproj"))
        return try XCTUnwrap(Bundle(path: path))
    }

    private func formatSpecifiers(in value: String) -> [String] {
        let pattern = "%(?:([0-9]+)\\$)?([@a-zA-Z]+)"
        let regex = try! NSRegularExpression(pattern: pattern)
        let range = NSRange(value.startIndex..., in: value)
        return regex.matches(in: value, range: range).enumerated().map { index, match in
            let position = match.range(at: 1).location == NSNotFound
                ? String(index + 1)
                : String(value[Range(match.range(at: 1), in: value)!])
            let type = String(value[Range(match.range(at: 2), in: value)!])
            return "\(position):\(type)"
        }.sorted()
    }

    func testFormatSpecifiersMatchAcrossLanguages() throws {
        let bundles = try AppLanguage.allCases.map { try bundle(for: $0) }
        for key in L10n.allCases {
            let reference = formatSpecifiers(in: key.localized(in: bundles[0]))
            for bundle in bundles.dropFirst() {
                XCTAssertEqual(
                    formatSpecifiers(in: key.localized(in: bundle)),
                    reference,
                    "\(key.rawValue) format specifiers diverge"
                )
            }
        }
    }

    func testFormattedStringsRenderInThreeLanguages() throws {
        for language in AppLanguage.allCases {
            let bundle = try bundle(for: language)
            let confirmation = SiriRideDialog.confirmation(
                category: .comfort,
                destinationTitle: "Parque Ibirapuera",
                fare: 30,
                minutes: 2,
                locale: language.locale,
                bundle: bundle
            )
            XCTAssertTrue(confirmation.contains("Parque Ibirapuera"), confirmation)
            XCTAssertFalse(confirmation.contains("%"), confirmation)
            let dispatched = SiriRideDialog.dispatched(
                category: .aurora,
                destinationTitle: "Parque Ibirapuera",
                minutes: 1,
                bundle: bundle
            )
            XCTAssertFalse(dispatched.contains("%"), dispatched)
            let climate = String(format: L10n.centerClimateRange.localized(in: bundle), "18\u{00B0}C", "24\u{00B0}C")
            XCTAssertFalse(climate.contains("%"), climate)
            let cancel = String(format: L10n.rideCancelConfirmMessage.localized(in: bundle), "R$ 8,00")
            XCTAssertFalse(cancel.contains("%"), cancel)
            for key in [L10n.paymentPointsBalance, .paymentPointsEarned, .rewardsMissing] {
                let rendered = String(format: key.localized(in: bundle), "42")
                XCTAssertTrue(rendered.contains("42"), rendered)
                XCTAssertFalse(rendered.contains("%"), rendered)
            }
        }
    }

    func testPointsTextClampsNegativeCounts() {
        XCTAssertFalse(PointsText.balance(-5).contains("-5"))
        XCTAssertFalse(PointsText.earned(-5).contains("-5"))
        XCTAssertFalse(PointsText.missing(-5).contains("-5"))
    }
}
