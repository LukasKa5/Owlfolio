import Foundation

/// The daily calls the user makes in the brief ("up" or "down" on a stock over 30 days), kept on this device with the
/// price at the time, so the next brief can show how each call is going and keep a running hit rate: a small game
/// with real stakes, the reason to come back tomorrow.
enum VoteLog {
  struct Entry: Codable, Hashable {
    var symbol: String
    var bullish: Bool
    var price: Double
    var date: Date
  }

  private static let key = "voteLog.entries"
  private static let rightKey = "voteLog.right"
  private static let scoredKey = "voteLog.scored"

  static var entries: [Entry] {
    guard let data = UserDefaults.standard.data(forKey: key),
          let list = try? JSONDecoder().decode([Entry].self, from: data) else { return [] }
    return list
  }

  private static func save(_ list: [Entry]) {
    UserDefaults.standard.set(try? JSONEncoder().encode(Array(list.suffix(60))), forKey: key)
  }

  /// One call per stock per day; a new call on the same day replaces the old one.
  static func record(symbol: String, bullish: Bool, price: Double, date: Date = .now) {
    var list = entries.filter { !($0.symbol == symbol && Calendar.current.isDate($0.date, inSameDayAs: date)) }
    list.append(Entry(symbol: symbol, bullish: bullish, price: price, date: date))
    save(list)
  }

  /// Calls from before today, newest first: what the brief reports on.
  static func earlier(than date: Date = .now) -> [Entry] {
    entries.filter { !Calendar.current.isDate($0.date, inSameDayAs: date) && $0.date < date }
      .sorted { $0.date > $1.date }
  }

  /// Whether a call is right so far: the price has moved the way the user said.
  static func isRight(_ entry: Entry, now price: Double) -> Bool {
    entry.bullish ? price >= entry.price : price <= entry.price
  }

  /// Every call made before today, scored once against today's price, so the hit rate grows day by day.
  static func score(prices: [String: Double]) -> (right: Int, total: Int) {
    let defaults = UserDefaults.standard
    var scored = Set(defaults.stringArray(forKey: scoredKey) ?? [])
    var right = defaults.integer(forKey: rightKey)
    for entry in earlier() {
      let id = "\(entry.symbol)|\(entry.date.timeIntervalSince1970)"
      guard !scored.contains(id), let price = prices[entry.symbol] else { continue }
      scored.insert(id)
      if isRight(entry, now: price) { right += 1 }
    }
    defaults.set(Array(scored), forKey: scoredKey)
    defaults.set(right, forKey: rightKey)
    return (right, scored.count)
  }
}
