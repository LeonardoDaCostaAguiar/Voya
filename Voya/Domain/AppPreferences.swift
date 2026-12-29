import SwiftUI

enum AppearanceMode: String, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var title: L10n {
        switch self {
        case .system: return .settingsAppearanceSystem
        case .light: return .settingsAppearanceLight
        case .dark: return .settingsAppearanceDark
        }
    }
}

enum UnitSystem: String, CaseIterable, Identifiable, Sendable {
    case metric
    case imperial

    var id: String { rawValue }

    var title: L10n {
        switch self {
        case .metric: return .settingsUnitsMetric
        case .imperial: return .settingsUnitsImperial
        }
    }
}

private struct UnitSystemKey: EnvironmentKey {
    static let defaultValue = UnitSystem.metric
}

extension EnvironmentValues {
    var unitSystem: UnitSystem {
        get { self[UnitSystemKey.self] }
        set { self[UnitSystemKey.self] = newValue }
    }
}
