import Foundation

enum Formatters {
    private static let currencyStyle = FloatingPointFormatStyle<Double>.Currency(code: "BRL")
    private static let oneFractionStyle = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(1))
    private static let dateTimeStyle = Date.FormatStyle.dateTime.day().month(.abbreviated).year().hour().minute()
    private static let timeStyle = Date.FormatStyle.dateTime.hour().minute()
    private static let dateOnlyStyle = Date.FormatStyle.dateTime.day().month(.abbreviated).year()

    static func currency(_ value: Double, locale: Locale = .current) -> String {
        let safe = value.isNaN ? 0 : min(max(value, -FarePolicy.maximumFare), FarePolicy.maximumFare)
        return safe.formatted(currencyStyle.locale(locale))
    }

    static func distance(_ meters: Double, units: UnitSystem = .metric, locale: Locale = .current) -> String {
        let value = meters.cappedNonNegative(100_000_000)
        switch units {
        case .metric:
            if value.rounded() < 1000 {
                return "\(Int(value.rounded())) m"
            }
            let kilometers = (value / 1000).formatted(oneFractionStyle.locale(locale))
            return "\(kilometers) km"
        case .imperial:
            let miles = value / 1609.344
            if miles < 0.1 {
                let feet = value * 3.28084
                return "\(Int((feet / 10).rounded() * 10)) ft"
            }
            let formatted = miles.formatted(oneFractionStyle.locale(locale))
            return "\(formatted) mi"
        }
    }

    static func duration(_ seconds: Double, minimumMinutes: Int = 0) -> String {
        let computed = Int((seconds.cappedNonNegative(600_000_000) / 60).rounded())
        let minutes = min(max(minimumMinutes, computed), 10_000_000)
        let hours = minutes / 60
        let remainder = minutes % 60
        if hours > 0 {
            return "\(hours) h \(remainder) min"
        }
        return "\(minutes) min"
    }

    private static func localized(_ style: Date.FormatStyle, locale: Locale, timeZone: TimeZone) -> Date.FormatStyle {
        var style = style
        style.locale = locale
        style.timeZone = timeZone
        return style
    }

    static func dateTime(_ date: Date, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        date.formatted(localized(dateTimeStyle, locale: locale, timeZone: timeZone))
    }

    static func time(_ date: Date, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        date.formatted(localized(timeStyle, locale: locale, timeZone: timeZone))
    }

    static func speed(_ kilometersPerHour: Double) -> String {
        "\(Int(kilometersPerHour.cappedNonNegative(100_000).rounded())) km/h"
    }

    static func temperature(_ celsius: Double, units: UnitSystem = .metric) -> String {
        let safe = celsius.isNaN ? 0 : min(max(celsius, -1_000), 1_000)
        switch units {
        case .metric: return "\(Int(safe.rounded()))\u{00B0}C"
        case .imperial: return "\(Int((safe * 9 / 5 + 32).rounded()))\u{00B0}F"
        }
    }

    static func dateOnly(_ date: Date, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        date.formatted(localized(dateOnlyStyle, locale: locale, timeZone: timeZone))
    }

    static func percent(_ value: Double) -> String {
        "\(Int(value.cappedNonNegative(100).rounded()))%"
    }

    static func discount(_ percent: Int) -> String {
        "-\(min(max(percent, 0), 100))%"
    }
}
