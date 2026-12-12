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

  /// Puts a fired alert away: it leaves Home's card and stays in the alert's history.
  @MainActor
  static func settle(_ alert: PriceAlert) {
    alert.seenAt = .now
  }

  /// Records that an alert fired when the push came from Owlfolio's server rather than this device's own check, so
  /// Home always shows it, whether the app was open, in the background, or closed. A notification already recorded
  /// (fired at or after it was delivered) is left as it is.
  @MainActor
  static func recordFired(_ notification: UNNotification, context: ModelContext) {
    let info = notification.request.content.userInfo
    guard info["aps"] != nil || info["alertID"] != nil,
          let id = (info["alertID"] as? String).flatMap(UUID.init),
          let alert = (try? context.fetch(FetchDescriptor<PriceAlert>(predicate: #Predicate { $0.id == id })))?.first
    else { return }
    let delivered = notification.date
    if let fired = alert.triggeredAt, fired >= delivered.addingTimeInterval(-15 * 60) { return }
    alert.triggeredAt = delivered
    alert.triggerCount += 1
    alert.conditionMet = true
    alert.seenAt = nil
    if !alert.repeats { alert.isActive = false }
    try? context.save()
  }

  /// Every alert push still in Notification Center, recorded as fired: the ones that arrived while the app was closed.
  @MainActor
  static func recordDelivered(context: ModelContext) async {
    let delivered = await UNUserNotificationCenter.current().deliveredNotifications()
    for notification in delivered { recordFired(notification, context: context) }
  }

  /// Leaves the alert on. It fires again once the price has left the condition and comes back.
  @MainActor
  static func keepWatching(_ alert: PriceAlert) {
    alert.isActive = true
    alert.repeats = true
    alert.seenAt = .now
  }
}
