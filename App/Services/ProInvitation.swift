import Foundation

/// When to show the Pro offer by itself, to people who don't have Pro, the way the subscriptions people keep paying
/// for do it: never in the first days, never twice in one week, only when the app has just been opened (not in the
/// middle of something), and fewer times over the months. Closing it is always enough to make it wait.
enum ProInvitation {
  private static let firstOpenKey = "proInvitation.firstOpen"
  private static let lastShownKey = "proInvitation.lastShown"
  private static let countKey = "proInvitation.count"

  /// Days after the first open, and then between offers; the gaps grow so it never feels like nagging.
  static let firstAfterDays = 3.0
  static let gapsInDays = [7.0, 14.0, 30.0]
  static let maximum = 6

  static func noteOpen(now: Date = .now) {
    let defaults = UserDefaults.standard
    if defaults.double(forKey: firstOpenKey) == 0 { defaults.set(now.timeIntervalSince1970, forKey: firstOpenKey) }
  }

  static func isDue(isPro: Bool, now: Date = .now) -> Bool {
    let defaults = UserDefaults.standard
    let first = defaults.double(forKey: firstOpenKey)
    let count = defaults.integer(forKey: countKey)
    guard !isPro, first > 0, count < maximum else { return false }
    let day = 86_400.0
    let t = now.timeIntervalSince1970
    guard t - first >= firstAfterDays * day else { return false }
    let last = defaults.double(forKey: lastShownKey)
    guard last > 0 else { return true }
    let gap = gapsInDays[min(max(count - 1, 0), gapsInDays.count - 1)]
    return t - last >= gap * day
  }

  static func noteShown(now: Date = .now) {
    let defaults = UserDefaults.standard
    defaults.set(now.timeIntervalSince1970, forKey: lastShownKey)
    defaults.set(defaults.integer(forKey: countKey) + 1, forKey: countKey)
  }
}
