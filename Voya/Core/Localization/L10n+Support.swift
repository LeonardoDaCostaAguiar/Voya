import SwiftUI

extension L10n {
    var key: LocalizedStringKey {
        LocalizedStringKey(rawValue)
    }

    var localized: String {
        LocalizedStringCache.shared.value(for: rawValue)
    }

    func localized(in bundle: Bundle) -> String {
        bundle.localizedString(forKey: rawValue, value: nil, table: nil)
    }
}

final class LocalizedStringCache: @unchecked Sendable {
    static let shared = LocalizedStringCache()

    private let lock = NSLock()
    private var values: [String: String] = [:]

    private init() {}

    func value(for key: String) -> String {
        lock.lock()
        defer { lock.unlock() }
        if let cached = values[key] {
            return cached
        }
        let resolved = String(localized: String.LocalizationValue(key))
        values[key] = resolved
        return resolved
    }
}

extension Text {
    init(_ l10n: L10n) {
        self.init(l10n.key)
    }
}

enum PointsText {
    static func key(count: Int, singular: L10n, plural: L10n) -> L10n {
        max(count, 0) == 1 ? singular : plural
    }

    static func balance(_ count: Int) -> String {
        String(format: key(count: count, singular: .paymentPointsBalanceSingular, plural: .paymentPointsBalance).localized, max(count, 0).formatted())
    }

    static func earned(_ count: Int) -> String {
        String(format: key(count: count, singular: .paymentPointsEarnedSingular, plural: .paymentPointsEarned).localized, max(count, 0).formatted())
    }

    static func missing(_ count: Int) -> String {
        String(format: key(count: count, singular: .rewardsMissingSingular, plural: .rewardsMissing).localized, max(count, 0).formatted())
    }
}
