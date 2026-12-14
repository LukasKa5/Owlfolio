import Foundation

/// Numbers about the user's own portfolio that no broker or stock app shows: how today ranks among the whole year's
/// days, a green-day streak, how far the portfolio sits from its own 1-year high, today against the S&P 500, and what
/// the dividends earn per day. All worked out on the device from a year of closes.
struct BriefStats {
  /// Today's place among the year's days: 1 is the best (or, on a down day, the toughest).
  var rank: Int?
  /// How many of the year's days moved less than today, 0…1.
  var calmerThan: Double?
  var isUpDay: Bool
  var greenStreak: Int
  var redStreak: Int
  /// 0 at a new high, otherwise negative.
  var fromHigh: Double?
  /// The portfolio's move today minus the S&P 500's, in percentage points (0.004 = 0.4 pts).
  var versusMarket: Double?
  var dividendsPerDay: Double

  init(summary: PortfolioSummary, market: Quote?) {
    let values = summary.performance(sessions: 260).values
    let returns = zip(values, values.dropFirst()).compactMap { $0 > 0 ? $1 / $0 - 1 : nil }
    let today = summary.dayChange
    isUpDay = today >= 0
    // The year before today, so today is ranked against the days behind it.
    let past = returns.dropLast()
    if past.count >= 20 {
      let rankAmong = isUpDay ? past.filter { $0 > today }.count : past.filter { $0 < today }.count
      rank = rankAmong + 1
      calmerThan = Double(past.filter { abs($0) > abs(today) }.count) / Double(past.count)
    }
    greenStreak = returns.reversed().prefix { $0 > 0 }.count
    redStreak = returns.reversed().prefix { $0 < 0 }.count
    if let high = values.max(), high > 0, let last = values.last {
      fromHigh = min(0, last / high - 1)
    }
    if let market { versusMarket = today - market.change }
    dividendsPerDay = summary.annualDividendIncome / 365
  }

  /// "1st", "2nd", "3rd"… in the user's language.
  static func ordinal(_ number: Int) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .ordinal
    return formatter.string(from: number as NSNumber) ?? "\(number)."
  }

  /// The hero line: how today ranks among the year's days.
  var headline: String? {
    guard let rank else { return nil }
    if rank == 1 { return isUpDay ? String(localized: "Your best day this year.") : String(localized: "Your toughest day this year.") }
    if rank <= 10 {
      let place = Self.ordinal(rank)
      return isUpDay ? String(localized: "Your \(place) best day this year.") : String(localized: "Your \(place) toughest day this year.")
    }
    guard let calmerThan else { return nil }
    let share = (1 - calmerThan).formatted(.percent.precision(.fractionLength(0)))
    return String(localized: "A calm one: \(share) of your days this year moved less.")
  }
}
