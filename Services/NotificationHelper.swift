import Foundation
import UserNotifications

/// Utilidad para gestionar permisos y programación de notificaciones locales.
struct NotificationHelper {
    static func requestAuthorization() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
                if let error {
                    print("Error solicitando permisos de notificación: \(error)")
                } else if !granted {
                    print("El usuario negó los permisos de notificación")
                }
            }
        }
    }

    static func scheduleNotification(
        title: String,
        body: String,
        timeInterval: TimeInterval,
        soundName: String? = nil,
        playSound: Bool = true
    ) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        if playSound {
            if let soundName, !soundName.isEmpty {
                content.sound = UNNotificationSound(named: UNNotificationSoundName(soundName))
            } else {
                content.sound = .default
            }
        } else {
            content.sound = nil
        }

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(timeInterval, 0.1), repeats: false)
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)

        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                print("No se pudo programar la notificación: \(error)")
            }
        }
    }
}
