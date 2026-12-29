import Foundation
import UserNotifications

enum DayPeriod: Equatable, Sendable {
    case morning
    case afternoon
    case night

    static func period(hour: Int) -> DayPeriod {
        switch hour {
        case 5..<12:
            return .morning
        case 12..<18:
            return .afternoon
        default:
            return .night
        }
    }

    static func period(for date: Date, calendar: Calendar = .current) -> DayPeriod {
        period(hour: calendar.component(.hour, from: date))
    }

    var messageKey: L10n {
        switch self {
        case .morning:
            return .arrivalAlertMorning
        case .afternoon:
            return .arrivalAlertAfternoon
        case .night:
            return .arrivalAlertNight
        }
    }
}

enum ArrivalAlertPolicy {
    static let thresholdMeters = 300.0

    static func shouldFire(remainingMeters: Double, alreadyFired: Bool) -> Bool {
        !alreadyFired && remainingMeters.isFinite && remainingMeters <= thresholdMeters
    }
}

protocol ArrivalNotifying: AnyObject {
    func requestAuthorizationIfNeeded()
    func notifyArrival(title: String, body: String)
}

final class NoopArrivalNotifier: ArrivalNotifying {
    func requestAuthorizationIfNeeded() {}

    func notifyArrival(title: String, body: String) {}
}

final class SystemArrivalNotifier: NSObject, ArrivalNotifying, UNUserNotificationCenterDelegate {
    private let center: UNUserNotificationCenter

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
        super.init()
        center.delegate = self
    }

    func requestAuthorizationIfNeeded() {
        center.getNotificationSettings { [weak self] settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            self?.center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
    }

    func notifyArrival(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: "voya.arrival.\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        center.add(request)
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }
}
