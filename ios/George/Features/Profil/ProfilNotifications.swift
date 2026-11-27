import Foundation
import UserNotifications

/// Schedules real local notifications for "Zkusit notifikaci" and shows them as a banner even while George is open.
final class ProfilNotifications: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ProfilNotifications()

    enum Outcome { case scheduled, denied, failed }

    /// Asks for permission if needed, then fires a notification after `delay` seconds.
    func send(title: String, body: String, delay: TimeInterval = 2, completion: @escaping (Outcome) -> Void) {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                self.schedule(title: title, body: body, delay: delay, completion: completion)
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                    if granted {
                        self.schedule(title: title, body: body, delay: delay, completion: completion)
                    } else {
                        DispatchQueue.main.async { completion(.denied) }
                    }
                }
            default:
                DispatchQueue.main.async { completion(.denied) }
            }
        }
    }

    private func schedule(title: String, body: String, delay: TimeInterval, completion: @escaping (Outcome) -> Void) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.threadIdentifier = "george-info"
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, delay), repeats: false)
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { error in
            DispatchQueue.main.async { completion(error == nil ? .scheduled : .failed) }
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }
}
