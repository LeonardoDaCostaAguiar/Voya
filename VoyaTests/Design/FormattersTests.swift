import XCTest
@testable import Voya

final class FormattersTests: XCTestCase {
    private let portuguese = Locale(identifier: "pt_BR")
    private let english = Locale(identifier: "en_US")

    func testCurrencyInPortuguese() {
        let text = Formatters.currency(12.5, locale: portuguese)
        XCTAssertTrue(text.contains("R$"))
        XCTAssertTrue(text.contains("12,50"))
    }

    func testCurrencyInEnglishKeepsBRL() {
        let text = Formatters.currency(12.5, locale: english)
        XCTAssertTrue(text.contains("12.50"))
        XCTAssertTrue(text.contains("R$") || text.contains("BRL"))
    }

    func testDistanceFormatting() {
        XCTAssertEqual(Formatters.distance(250), "250 m")
        XCTAssertEqual(Formatters.distance(1500, locale: portuguese), "1,5 km")
        XCTAssertEqual(Formatters.distance(1500, locale: english), "1.5 km")
        XCTAssertEqual(Formatters.distance(-5), "0 m")
        XCTAssertEqual(Formatters.distance(999.6, locale: english), "1.0 km")
    }

    func testDistanceChangesOnEveryStandardTick() {
        let step = SimulationConfig.standard.metersPerTick
        XCTAssertEqual(SimulationConfig.standard.tickInterval, 0.25)
        XCTAssertEqual(step, 14)
        XCTAssertNotEqual(Formatters.distance(674), Formatters.distance(674 - step))
        XCTAssertNotEqual(Formatters.distance(660), Formatters.distance(660 - step))
        XCTAssertNotEqual(Formatters.distance(646), Formatters.distance(646 - step))
    }

    func testDurationFormatting() {
        XCTAssertEqual(Formatters.duration(0), "0 min")
        XCTAssertEqual(Formatters.duration(0, minimumMinutes: 1), "1 min")
        XCTAssertEqual(Formatters.duration(600), "10 min")
        XCTAssertEqual(Formatters.duration(3900), "1 h 5 min")
        XCTAssertEqual(Formatters.duration(7200), "2 h 0 min")
    }

    func testDateTimeShowsDayMonthYearAndTime() {
        let text = Formatters.dateTime(Date(timeIntervalSince1970: 1_781_524_800), locale: portuguese)
        XCTAssertTrue(text.contains("2026"), text)
        XCTAssertTrue(text.contains(":"), text)
    }

    func testSpeedFormatting() {
        XCTAssertEqual(Formatters.speed(0), "0 km/h")
        XCTAssertEqual(Formatters.speed(50.4), "50 km/h")
        XCTAssertEqual(Formatters.speed(-3), "0 km/h")
    }

    func testTemperatureFormatting() {
        XCTAssertEqual(Formatters.temperature(23.6), "24\u{00B0}C")
        XCTAssertEqual(Formatters.temperature(-1.2), "-1\u{00B0}C")
    }

    func testDiscountFormatting() {
        XCTAssertEqual(Formatters.discount(35), "-35%")
    }

    func testTimeShowsHourAndMinuteOnly() {
        let text = Formatters.time(Date(timeIntervalSince1970: 1_781_524_800), locale: portuguese)
        XCTAssertTrue(text.contains(":"), text)
        XCTAssertFalse(text.contains("2026"), text)
    }

    func testImperialDistance() {
        XCTAssertEqual(Formatters.distance(1609.344, units: .imperial, locale: english), "1.0 mi")
        XCTAssertEqual(Formatters.distance(8046.72, units: .imperial, locale: english), "5.0 mi")
        XCTAssertEqual(Formatters.distance(100, units: .imperial, locale: english), "330 ft")
        XCTAssertEqual(Formatters.distance(0, units: .imperial, locale: english), "0 ft")
        XCTAssertEqual(Formatters.distance(-5, units: .imperial, locale: english), "0 ft")
    }

    func testMetricDistanceIsTheDefault() {
        XCTAssertEqual(Formatters.distance(450), "450 m")
        XCTAssertEqual(Formatters.distance(450, units: .metric), "450 m")
        XCTAssertEqual(Formatters.distance(12_400, units: .metric, locale: english), "12.4 km")
    }

    func testSpeedIsAlwaysKilometersPerHour() {
        XCTAssertEqual(Formatters.speed(0), "0 km/h")
        XCTAssertEqual(Formatters.speed(50.4), "50 km/h")
        XCTAssertEqual(Formatters.speed(80), "80 km/h")
        XCTAssertEqual(Formatters.speed(-3), "0 km/h")
    }

    func testFahrenheitTemperature() {
        XCTAssertEqual(Formatters.temperature(20, units: .imperial), "68\u{00B0}F")
        XCTAssertEqual(Formatters.temperature(0, units: .imperial), "32\u{00B0}F")
        XCTAssertEqual(Formatters.temperature(-10, units: .imperial), "14\u{00B0}F")
        XCTAssertEqual(Formatters.temperature(20, units: .metric), "20\u{00B0}C")
    }

    func testDateOnlyAndPercent() {
        let text = Formatters.dateOnly(Date(timeIntervalSince1970: 1_781_524_800), locale: portuguese)
        XCTAssertTrue(text.contains("2026"), text)
        XCTAssertFalse(text.contains(":"), text)
        XCTAssertEqual(Formatters.percent(66.6), "67%")
        XCTAssertEqual(Formatters.percent(0), "0%")
    }
}
