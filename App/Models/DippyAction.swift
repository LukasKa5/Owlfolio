import Foundation

/// A place in Dipwise that Dippy can take the user to from his chat: a "Take me there" button under his answer.
enum DippyAction: String, CaseIterable, Identifiable, Codable {
  case home, watchlist, alerts, flock, portfolio, investorProfile, incomePlanner, dailyBrief, progress, addStock, pro
  case settingsProfile, settingsAlerts, settingsBrief, settingsPortfolio, settingsFlock, settingsAppearance, settingsSiri
  case settingsData, settingsSupport

  var id: Self { self }

  /// The button's label.
  var title: String {
    switch self {
    case .home: String(localized: "Open Home")
    case .watchlist: String(localized: "Open the Watchlist")
    case .alerts: String(localized: "Open Alerts")
    case .flock: String(localized: "Open the Flock")
    case .portfolio: String(localized: "Open Your Portfolio")
    case .investorProfile: String(localized: "Open Your Investor Profile")
    case .incomePlanner: String(localized: "Open the Income Planner")
    case .dailyBrief: String(localized: "Start Today's Brief")
    case .progress: String(localized: "Open Your Progress")
    case .addStock: String(localized: "Add a Stock")
    case .pro: String(localized: "See Owlfolio Pro")
    case .settingsProfile: String(localized: "Open Your Profile")
    case .settingsAlerts: String(localized: "Open Alert Settings")
    case .settingsBrief: String(localized: "Open Daily Brief Settings")
    case .settingsPortfolio: String(localized: "Open Portfolio Settings")
    case .settingsFlock: String(localized: "Open Flock Settings")
    case .settingsAppearance: String(localized: "Open Appearance")
    case .settingsSiri: String(localized: "Open Siri & Shortcuts")
    case .settingsData: String(localized: "Open Your Data")
    case .settingsSupport: String(localized: "Contact Support")
    }
  }

  var systemImage: String {
    switch self {
    case .home: "house"
    case .watchlist: "list.bullet"
    case .alerts, .settingsAlerts: "bell"
    case .flock, .settingsFlock: "person.3"
    case .portfolio, .settingsPortfolio: "chart.pie"
    case .investorProfile: "person.text.rectangle"
    case .incomePlanner: "leaf"
    case .dailyBrief, .settingsBrief: "sun.max"
    case .progress: "flame"
    case .addStock: "plus"
    case .pro: "crown"
    case .settingsProfile: "person.crop.circle"
    case .settingsAppearance: "paintbrush"
    case .settingsSiri: "waveform"
    case .settingsData: "lock.shield"
    case .settingsSupport: "envelope"
    }
  }

  /// The Settings section it scrolls to, for the settings actions.
  var settingsSection: SettingsSection? {
    switch self {
    case .settingsProfile: .profile
    case .settingsAlerts: .alerts
    case .settingsBrief: .brief
    case .settingsPortfolio: .portfolio
    case .settingsFlock: .flock
    case .settingsAppearance: .appearance
    case .settingsSiri: .siri
    case .settingsData: .data
    case .settingsSupport: .support
    default: nil
    }
  }

  /// What the on-device model sees for each place, so it can pick the right one.
  static var catalog: String {
    """
    home: Home with the portfolio chart, plans and Today's Market. watchlist: every stock followed. alerts: every alert, \
    filters Active, Buy, Sell, Smart, History. flock: the anonymous community. portfolio: value, returns, allocation, \
    dividends, risk, You vs the Market. investorProfile: the user's investor DNA and blind spots. incomePlanner: when \
    dividends reach a monthly goal. dailyBrief: today's one-minute brief. progress: streak, daily quests, achievements, \
    Dippy's outfits, Dip Journal. addStock: search and add a stock. pro: Dipwise Pro and its price. settingsProfile: \
    sign in, Pro status, Restore Purchases, Manage Subscription, redeem code. settingsAlerts: notifications, early \
    warning distance, big portfolio days, deliver quietly. settingsBrief: daily brief reminder and its time. \
    settingsPortfolio: currency, cash for buying dips, import from broker or CSV. settingsFlock: sharing with the \
    Flock. settingsAppearance: language and theme. settingsSiri: Siri phrases and Shortcuts. settingsData: export or \
    delete all data. settingsSupport: rate, contact support, privacy policy. none: no place fits.
    """
  }
}

/// The parts of Settings Dippy can scroll to.
enum SettingsSection: String, Hashable {
  case profile, alerts, brief, portfolio, flock, appearance, siri, data, support
}
