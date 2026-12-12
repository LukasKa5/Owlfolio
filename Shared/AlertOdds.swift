import Foundation

/// How likely an alert is to fire, estimated from the stock's own price history.
struct AlertOdds {
  /// Chance of triggering within about a month (21 trading days).
  var monthChance: Double
  /// Chance of triggering within about three months (63 trading days).
  var quarterChance: Double
  /// The most recent session that would have triggered the alert.
  var lastTriggered: Date?
  /// Sessions in the past year that met the condition.
  var sessionsMet: Int
  /// Typical daily move, as a fraction.
  var dailyVolatility: Double

  init?(rule: AlertRule, quote: Quote) {
    // A missing or zero close, or a split the data didn't adjust for, would read as an enormous move and make every
    // level look certain, so only real prices and believable day-to-day moves (under 40%) count.
    let closes = quote.closes.filter { $0.isFinite && $0 > 0 }
    guard closes.count > 30, quote.price > 0 else { return nil }
    let returns = zip(closes.dropFirst(), closes).map { log($0 / $1) }.filter { abs($0) < log(1.4) }
    guard returns.count > 20 else { return nil }
    let mean = returns.reduce(0, +) / Double(returns.count)
    let variance = returns.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(max(returns.count - 1, 1))
    let sigma = sqrt(variance)
    guard sigma > 0 else { return nil }
    dailyVolatility = sigma

    if rule.kind == .dailyMove {
      // Counted on the unfiltered closes, so each day's move keeps its date; glitches are skipped the same way.
      let raw = quote.closes
      let hitDays = raw.indices.dropFirst().filter { day in
        guard raw[day - 1] > 0, raw[day] > 0 else { return false }
        let move = abs(raw[day] / raw[day - 1] - 1)
        return move >= rule.percent && move < 0.4
      }
      let daily = Double(hitDays.count) / Double(returns.count)
      monthChance = min(1 - pow(1 - daily, 21), 0.99)
      quarterChance = min(1 - pow(1 - daily, 63), 0.99)
      sessionsMet = hitDays.count
      lastTriggered = hitDays.last.flatMap { quote.dates.indices.contains($0) ? quote.dates[$0] : nil }
      return
    }

    guard let level = rule.triggerLevel(for: quote), level > 0 else { return nil }
    // Which way the price has to go, not which side of the trade: a stop loss is a sell that waits for a fall.
    let met: (Double) -> Bool = rule.triggersBelow ? { $0 <= level } : { $0 >= level }
    if met(quote.price) {
      monthChance = 1
      quarterChance = 1
    } else {
      // Chance a random walk with this volatility touches the level (reflection principle).
      let distance = abs(log(level / quote.price))
      // Never "certain" for a level the price hasn't reached: that's reserved for one already met.
      monthChance = min(2 * Self.normalCDF(-distance / (sigma * sqrt(21))), 0.99)
      quarterChance = min(2 * Self.normalCDF(-distance / (sigma * sqrt(63))), 0.99)
    }
    let inZone: (Double) -> Bool = rule.kind.isZone && rule.upper > rule.lower ? { $0 >= rule.lower && $0 <= rule.upper } : met
    // The unfiltered closes, so each still lines up with its date.
    sessionsMet = quote.closes.filter { $0 > 0 && inZone($0) }.count
    let lastIndex = quote.closes.lastIndex { $0 > 0 && met($0) }
    lastTriggered = lastIndex.flatMap { quote.dates.indices.contains($0) ? quote.dates[$0] : nil }
  }

  /// A short, plain-language summary for rows.
  var headline: String {
    "\(monthChance.formatted(.percent.precision(.fractionLength(0)))) chance in 30 days"
  }

  var lastTriggeredText: String {
    guard let lastTriggered else { return String(localized: "Not reached in the past year") }
    if Calendar.current.isDateInToday(lastTriggered) { return String(localized: "Reached today") }
    return String(localized: "Last reached \(lastTriggered.formatted(.relative(presentation: .named)))")
  }

  private static func normalCDF(_ x: Double) -> Double {
    0.5 * erfc(-x / sqrt(2))
  }
}
