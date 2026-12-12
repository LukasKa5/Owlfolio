import Foundation
import Observation

/// Today's biggest winners and losers among the stocks people actually follow: well-known names plus whatever the
/// flock is busy with. One shared list for every user, so the quote proxy answers it from its cache.
@MainActor
@Observable
final class MarketMovers {
  static let shared = MarketMovers()

  private(set) var quotes: [Quote] = [] {
    // Ranked once when prices arrive, not on every redraw of Home: each quote's change is worked out once, then sorted.
    didSet {
      let ranked = quotes.map { (quote: $0, change: $0.change) }
      winners = ranked.filter { $0.change > 0 }.sorted { $0.change > $1.change }.prefix(5).map(\.quote)
      losers = ranked.filter { $0.change < 0 }.sorted { $0.change < $1.change }.prefix(5).map(\.quote)
    }
  }
  private(set) var winners: [Quote] = []
  private(set) var losers: [Quote] = []
  private var loadedAt: Date?

  /// Household names on both sides of the Atlantic, so the board is never empty before the flock is big.
  /// Also the Dip Scanner's universe, so it scans the stocks and ETFs people buy most on both sides of the Atlantic.
  static let popular = ["AAPL", "MSFT", "NVDA", "AMZN", "GOOGL", "META", "TSLA", "AVGO", "AMD", "NFLX", "PLTR", "JPM",
                        "V", "MA", "COST", "KO", "PEP", "DIS", "UBER", "INTC", "ORCL", "CRM", "ADBE", "ASML", "LLY", "UNH",
                        "JNJ", "PG", "WMT", "MCD", "NKE", "PYPL", "SHOP", "COIN", "O", "VOO", "QQQ", "SCHD",
                        "SAP.DE", "SIE.DE", "ALV.DE", "RHM.DE", "MBG.DE", "DTE.DE", "BAS.DE", "BAYN.DE", "IFX.DE", "VOW3.DE",
                        "EUNL.DE", "VWCE.DE"]


  /// Loads at most every 15 minutes, the pace the data updates at.
  func load(adding symbols: [String]) async {
    if let loadedAt, Date.now.timeIntervalSince(loadedAt) < 15 * 60, !quotes.isEmpty { return }
    loadedAt = .now
    let universe = Array(Set(Self.popular + symbols.prefix(24))).filter(MarketData.isSupported)
    let fresh = await QuoteService().quotes(for: universe)
    quotes = fresh.values.filter { $0.price > 0 }
  }
}
