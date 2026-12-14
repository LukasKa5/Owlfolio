import Foundation
import UserNotifications

/// Once a week, after Friday's close (or the first time the app runs that weekend): how the week went, against the
/// S&P 500, the best and worst stock, and the plan closest to happening. A reason to look back in every week, on by
/// default, off in Settings.
enum WeeklyReportNotice {
  static let enabledKey = "notifications.weeklyReport"
  private static let sentKey = "notifications.weeklyReport.sentWeek"

  static var isEnabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

  @MainActor
  static func check(now: Date = .now) async {
    guard isEnabled, isWeekDone(at: now), let report = WeekReport.load() else { return }
    let calendar = MarketClock.calendar
    let week = "\(calendar.component(.yearForWeekOfYear, from: now))-\(calendar.component(.weekOfYear, from: now))"
    guard UserDefaults.standard.string(forKey: sentKey) != week else { return }
    let content = UNMutableNotificationContent()
    content.title = report.headline
    content.body = report.details.isEmpty ? String(localized: "Open Owlfolio for your week.") : report.details
    content.sound = .default
    content.threadIdentifier = "weekly-report"
    content.userInfo = ["route": "portfolio"]
    try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "weekly-\(week)", content: content, trigger: nil))
    UserDefaults.standard.set(week, forKey: sentKey)
  }

  /// Friday from 30 minutes after the US close, and the weekend.
  private static func isWeekDone(at date: Date) -> Bool {
    let calendar = MarketClock.calendar
    let weekday = calendar.component(.weekday, from: date)
    if weekday == 7 || weekday == 1 { return true }
    guard weekday == 6 else { return false }
    let minutes = calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
    return minutes >= 16 * 60 + 30
  }
}
