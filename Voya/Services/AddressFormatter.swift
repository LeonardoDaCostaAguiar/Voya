import CoreLocation
import Foundation

enum AddressFormatter {
    static func string(street: String?, number: String?, district: String?, city: String?) -> String {
        let streetName = clean(street)
        let streetNumber = clean(number)
        var first = streetName
        if !streetName.isEmpty, !streetNumber.isEmpty {
            first = "\(streetName), \(streetNumber)"
        }
        let rest = [clean(district), clean(city)]
            .filter { !$0.isEmpty }
            .reduce(into: [String]()) { result, part in
                if !result.contains(part) {
                    result.append(part)
                }
            }
            .joined(separator: ", ")
        return [first, rest]
            .filter { !$0.isEmpty }
            .joined(separator: " - ")
    }

    static func string(for placemark: CLPlacemark) -> String {
        string(
            street: placemark.thoroughfare,
            number: placemark.subThoroughfare,
            district: placemark.subLocality,
            city: placemark.locality
        )
    }

    private static func clean(_ value: String?) -> String {
        value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}
