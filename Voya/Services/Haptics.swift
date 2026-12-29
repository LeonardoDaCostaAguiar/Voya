import SwiftUI
import UIKit

enum HapticKind: Equatable, Sendable {
    case selection
    case light
    case medium
    case heavy
    case success
    case warning
    case error
}

protocol HapticFeedbackProviding: AnyObject {
    func play(_ kind: HapticKind)
}

final class NoopHaptics: HapticFeedbackProviding {
    func play(_ kind: HapticKind) {}
}

final class SystemHaptics: HapticFeedbackProviding {
    private let settings: AppSettings
    private let selection = UISelectionFeedbackGenerator()
    private let notification = UINotificationFeedbackGenerator()

    init(settings: AppSettings) {
        self.settings = settings
    }

    func play(_ kind: HapticKind) {
        guard settings.hapticsEnabled else { return }
        switch kind {
        case .selection:
            selection.selectionChanged()
        case .light:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .medium:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .heavy:
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case .success:
            notification.notificationOccurred(.success)
        case .warning:
            notification.notificationOccurred(.warning)
        case .error:
            notification.notificationOccurred(.error)
        }
    }
}

private struct HapticsKey: EnvironmentKey {
    static let defaultValue: HapticFeedbackProviding = NoopHaptics()
}

extension EnvironmentValues {
    var haptics: HapticFeedbackProviding {
        get { self[HapticsKey.self] }
        set { self[HapticsKey.self] = newValue }
    }
}
