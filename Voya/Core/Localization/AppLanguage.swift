import Foundation

enum AppLanguage: String, CaseIterable {
    case portugueseBrazil = "pt-BR"
    case english = "en"
    case spanish = "es"

    var code: String { rawValue }

    var locale: Locale {
        Locale(identifier: rawValue.replacingOccurrences(of: "-", with: "_"))
    }

    static func resolve(preferred: [String]) -> AppLanguage {
        for identifier in preferred {
            let lowercased = identifier.lowercased()
            if lowercased.hasPrefix("pt") { return .portugueseBrazil }
            if lowercased.hasPrefix("es") { return .spanish }
            if lowercased.hasPrefix("en") { return .english }
        }
        return .portugueseBrazil
    }

    static var current: AppLanguage {
        resolve(preferred: Bundle.main.preferredLocalizations)
    }
}
