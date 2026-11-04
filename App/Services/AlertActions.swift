import Foundation
import SwiftData
import UserNotifications

/// What people can do the moment an alert fires, right on the notification or on Home:
/// "Seen" settles it, "Keep Watching" leaves it on so it fires again the next time the price comes back, and
/// "Remind Me Later" brings the same notification back in an hour.
enum AlertActions {
  static let category = "ALERT_REACHED"
  static let seen = "SEEN"
  static let keepWatching = "KEEP_WATCHING"
  static let later = "LATER"

  static func register() {
    let actions = [
      UNNotificationAction(identifier: seen, title: String(localized: "Done, Turn Off"), options: [], icon: UNNotificationActionIcon(systemImageName: "checkmark")),
      UNNotificationAction(identifier: keepWatching, title: String(localized: "Alert Me Again Next Time"), options: [], icon: UNNotificationActionIcon(systemImageName: "binoculars")),
      UNNotificationAction(identifier: later, title: String(localized: "Remind Me in an Hour"), options: [], icon: UNNotificationActionIcon(systemImageName: "clock")),
    ]
    let category = UNNotificationCategory(identifier: category, actions: actions, intentIdentifiers: [], options: [])
    UNUserNotificationCenter.current().setNotificationCategories([category])
  }

  /// Handles a tap on one of the actions. Returns false for a plain tap, which opens the stock as before.
  @MainActor
  static func handle(_ response: UNNotificationResponse, context: ModelContext) async -> Bool {
    let info = response.notification.request.content.userInfo
    guard [seen, keepWatching, later].contains(response.actionIdentifier),
          let id = (info["alertID"] as? String).flatMap(UUID.init) else { return false }
    let alert = (try? context.fetch(FetchDescriptor<PriceAlert>(predicate: #Predicate { $0.id == id })))?.first
    switch response.actionIdentifier {
    case seen:
      alert?.seenAt = .now
    case keepWatching:
      if let alert { keepWatching(alert) }
    default:
      let content = response.notification.request.content.mutableCopy() as? UNMutableNotificationContent
      if let content {
        let request = UNNotificationRequest(identifier: "\(id)-later-\(Date.now.timeIntervalSince1970)", content: content,
                                            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3600, repeats: false))
        try? await UNUserNotificationCenter.current().add(request)
      }
    }
    try? context.save()
    return true
  }

  /// Leaves the alert on. It fires again once the price has left the condition and comes back.
  @MainActor
  static func keepWatching(_ alert: PriceAlert) {
    alert.isActive = true
    alert.repeats = true
    alert.seenAt = .now
  }
}
