import Foundation
import UserNotifications

/// Notification la veille de l'expiration. Elle est programmée sur l'iPhone, sans aucun serveur.
enum ExpiryReminder {
    private static let identifier = "expiration"

    /// Programme (ou retire) le rappel. Renvoie faux si iOS refuse les notifications à NoScroll.
    @discardableResult
    static func update(enabled: Bool) async -> Bool {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        guard enabled else { return true }
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }

        let expiration = InstallInfo.expirationDate
        guard let date = InstallInfo.reminderDate(expiration: expiration, now: Date()) else { return true }
        let content = UNMutableNotificationContent()
        content.title = "NoScroll expire demain"
        content.body = "Relance Sideloadly sur ton PC pour la réinstaller. Tes connexions seront conservées."
        content.sound = .default
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        return true
    }
}
