import Foundation

/// Where prices come from, and how fresh they are.
///
/// Prices come from Marketstack's Professional plan through Dipwise's own quote proxy (Backend/quote-proxy), which
/// holds the key and caches each stock once for everyone. Prices refresh every 15 minutes for everyone. US stocks and
/// ETFs have a 1D chart; every other exchange has its latest price and daily history. Real-time for Pro is built in
/// and switched off with `offersRealTime`, ready for when revenue covers exchange fees.
enum MarketData {
  /// Your deployed quote proxy, such as https://dipwise-quotes.yourname.workers.dev. Nil reads Yahoo Finance
  /// directly in development builds; release builds then have no prices, so set it before submitting.
  static let proxyURL: URL? = nil

  /// Yahoo-style exchange suffixes the proxy can price, matching `EXCHANGES` in worker.js.
  static let exchangeSuffixes: Set<String> = [
    "DE", "F", "L", "AS", "PA", "BR", "MI", "MC", "SW", "VI", "ST", "CO", "HE", "OL", "LS", "IR", "T", "HK", "KS", "AX",
    "TO", "V", "SI", "NS", "BO", "SA", "MX",
  ]

  /// The exchange suffix of a symbol, like "DE" for SAP.DE, or nil for US listings.
  static func exchangeSuffix(of symbol: String) -> String? {
    guard let dot = symbol.lastIndex(of: "."), dot != symbol.startIndex else { return nil }
    let suffix = String(symbol[symbol.index(after: dot)...]).uppercased()
    return exchangeSuffixes.contains(suffix) ? suffix : nil
  }

  /// Only US stocks and ETFs have intraday prices on the Marketstack plan, so only they get a 1D chart.
  static func hasIntradayChart(_ symbol: String) -> Bool {
    exchangeSuffix(of: symbol) == nil && isSupported(symbol)
  }

  /// Crypto and index levels aren't on the plan. Indexes are followed through ETFs that track them.
  static func isSupported(_ symbol: String) -> Bool {
    !symbol.hasPrefix("^") && !symbol.uppercased().hasSuffix("-USD") && !symbol.contains("=")
  }

  /// The ETF Dipwise follows for an index symbol saved by an older version.
  static func trackingETF(for symbol: String) -> String {
    ["^GSPC": "SPY", "^IXIC": "QQQ", "^NDX": "QQQ", "^DJI": "DIA", "^RUT": "IWM"][symbol] ?? symbol
  }

  /// How late prices are, for everyone while real-time is off, and for free members once it's on.
  static let freeDelay: TimeInterval = 15 * 60

  /// Whether Dipwise Pro includes real-time prices. Off at launch: turn it on once exchange display fees are
  /// licensed and paid for, and the proxy verifies Pro before serving real-time.
  static let offersRealTime = false

  private static let realTimeKey = "marketData.realTime"

  /// Real-time prices for Pro members, when offered. Stored in the App Group so widgets and background refreshes agree.
  static var isRealTime: Bool {
    get { offersRealTime && AppGroup.defaults.bool(forKey: realTimeKey) }
    set { AppGroup.defaults.set(newValue, forKey: realTimeKey) }
  }

  static var delay: TimeInterval { isRealTime ? 0 : freeDelay }
}
