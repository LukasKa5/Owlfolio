import Foundation

/// A buy zone played back over the last year of daily closes: each time the price came down into the zone, and what
/// buying at that close would be worth today. It turns "set a buy zone" from a promise into something people can see
/// working on their own stock. History, not a forecast.
struct ZoneReplay {
  struct Entry: Identifiable {
    var index: Int
    var date: Date
    var price: Double
    var returnSince: Double
    var id: Int { index }
  }

  var symbol: String
  var closes: [Double]
  var dates: [Date]
  var zone: ClosedRange<Double>
  var entries: [Entry]
  /// The lowest close of the year, for when the zone was never reached.
  var lowestClose: Double

  /// The average return of buying at every entry, held until today.
  var averageReturn: Double? {
    entries.isEmpty ? nil : entries.map(\.returnSince).reduce(0, +) / Double(entries.count)
  }

  /// How far the year's lowest close stayed above the zone, when it never got there.
  var missedBy: Double? {
    guard entries.isEmpty, zone.upperBound > 0 else { return nil }
    return lowestClose / zone.upperBound - 1
  }

  /// Nil without enough history or a zone.
  init?(symbol: String, quote: Quote, rule: AlertRule, sessions: Int = 252) {
    let closes = Array(quote.closes.suffix(sessions))
    guard closes.count >= 40, let current = closes.last, current > 0 else { return nil }
    let dates = quote.dates.count >= closes.count ? Array(quote.dates.suffix(closes.count)) : []
    let low = rule.lower
    let high = max(rule.lower, rule.upper)
    guard high > 0 else { return nil }
    self.symbol = symbol
    self.closes = closes
    self.dates = dates
    zone = low...high
    lowestClose = closes.min() ?? current
    // An entry is a close at or under the zone's top after closes above it, so a week spent in the zone counts once.
    // The last close isn't one: that's today, not history.
    var entries: [Entry] = []
    var wasAbove = closes.first.map { $0 > high } ?? true
    for (index, close) in closes.enumerated().dropLast() {
      if close <= high {
        if wasAbove {
          let date = dates.indices.contains(index) ? dates[index] : .now
          entries.append(Entry(index: index, date: date, price: close, returnSince: current / close - 1))
        }
        wasAbove = false
      } else {
        wasAbove = true
      }
    }
    self.entries = entries
  }
}
