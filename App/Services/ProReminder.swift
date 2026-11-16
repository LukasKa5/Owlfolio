import Foundation

/// When to show Owlfolio Pro to someone who hasn't bought it, without nagging. The rules the best subscription apps
/// use: never in the first days, never twice in a short time, never while something else is going on, only on a
/// calm open of Home, and fewer and fewer times until it stops asking at all.
enum ProReminder {
  private static let firstOpenKey = "proReminder.firstOpen"
  private static let opensKey = "proReminder.opens"
  private static let lastShownKey = "proReminder.lastShown"
  private static let timesKey = "proReminder.times"

  /// After the third day and the fifth open; then a week apart, then two, then a month. Six times in all.
  private static let gaps: [TimeInterval] = [7, 14, 30, 30, 45].map { $0 * 86_400 }
  private static let maxTimes = 6

  /// Counts one open of Home. Call once per launch.
  static func noteOpen(now: Date = .now, defaults: UserDefaults = .standard) {
    if defaults.object(forKey: firstOpenKey) == nil { defaults.set(now, forKey: firstOpenKey) }
    defaults.set(defaults.integer(forKey: opensKey) + 1, forKey: opensKey)
  }

  /// Whether this open is a good moment. `lastPaywall` is the last time the user saw Pro anywhere, by their own choice.
  static func isDue(isPro: Bool, now: Date = .now, defaults: UserDefaults = .standard) -> Bool {
    guard !isPro, let first = defaults.object(forKey: firstOpenKey) as? Date else { return false }
    let times = defaults.integer(forKey: timesKey)
    guard times < maxTimes, defaults.integer(forKey: opensKey) >= 5, now.timeIntervalSince(first) >= 3 * 86_400 else { return false }
    guard let last = defaults.object(forKey: lastShownKey) as? Date else { return true }
    return now.timeIntervalSince(last) >= gaps[min(times - 1, gaps.count - 1)]
  }

  /// Called whenever Pro is shown, reminder or not, so a paywall the user opened themselves also resets the clock.
  static func noteShown(isReminder: Bool, now: Date = .now, defaults: UserDefaults = .standard) {
    defaults.set(now, forKey: lastShownKey)
    if isReminder { defaults.set(defaults.integer(forKey: timesKey) + 1, forKey: timesKey) }
  }
}
