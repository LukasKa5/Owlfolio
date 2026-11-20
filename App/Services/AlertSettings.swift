import Foundation

/// User preferences, read from UserDefaults so background refreshes can use them too.
enum AlertSettings {
  static let headsUpEnabledKey = "headsUpEnabled"
  static let bigDaysKey = "alerts.bigPortfolioDays"
  static let headsUpThresholdKey = "headsUpThreshold"
  static let shareWithFlockKey = "shareWithFlock"
  static let isProKey = "isProCached"
  static let baseCurrencyKey = "baseCurrency"
  static let cashBalanceKey = "cashBalance"
  static let quietHoursKey = "quietHoursEnabled"
  static let briefReminderKey = "briefReminderEnabled"
  static let briefReminderMinutesKey = "briefReminderMinutes"
  static let investorStyleKey = "investorStyle"
  static let showsBriefKey = "showsDailyBrief"
  static let briefHiddenDayKey = "briefHiddenDay"

  static var briefReminderEnabled: Bool {
    let showsBrief = UserDefaults.standard.object(forKey: showsBriefKey) as? Bool ?? true
    return showsBrief && (UserDefaults.standard.object(forKey: briefReminderKey) as? Bool ?? true)
  }

  /// Minutes after midnight for the daily brief reminder: 8:00 in the morning by default, when the brief recaps the
  /// last session before the US open. Morning sends fit a news-like recap best, and stay out of quiet hours.
  static let defaultBriefMinutes = 8 * 60
  static var briefReminderMinutes: Int {
    UserDefaults.standard.object(forKey: briefReminderMinutesKey) as? Int ?? defaultBriefMinutes
  }

  static var headsUpEnabled: Bool {
    UserDefaults.standard.object(forKey: headsUpEnabledKey) as? Bool ?? false
  }

  /// A notification when the whole portfolio moves 3% or more in a day, up or down.
  static var bigDaysEnabled: Bool {
    UserDefaults.standard.object(forKey: bigDaysKey) as? Bool ?? true
  }

  static var headsUpThreshold: Double {
    let value = UserDefaults.standard.double(forKey: headsUpThresholdKey)
    return value > 0 ? value : 0.03
  }

  static var shareWithFlock: Bool {
    UserDefaults.standard.bool(forKey: shareWithFlockKey)
  }

  /// Sharing the portfolio mix (weights only) is a separate choice, off until the user turns it on.
  static var sharePortfolio: Bool {
    shareWithFlock
  }

  static var isPro: Bool {
    UserDefaults.standard.bool(forKey: isProKey)
  }

  static var quietHours: Bool {
    UserDefaults.standard.bool(forKey: quietHoursKey)
  }

  static var defaultBaseCurrency: String {
    Locale.current.currency?.identifier ?? "USD"
  }

  static var baseCurrency: String {
    UserDefaults.standard.string(forKey: baseCurrencyKey) ?? defaultBaseCurrency
  }

  static let supportedCurrencies = ["USD", "EUR", "GBP", "CHF", "CZK", "PLN", "SEK", "NOK", "DKK", "CAD", "AUD", "JPY"]
}

enum FreeTier {
  /// Enough for five stocks with a buy and a sell zone: plenty to love the app, and where a serious investor outgrows it.
  static let maxActiveAlerts = 10
}
