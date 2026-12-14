import Foundation

/// Sector, industry and country for any stock, from the quote server (Marketstack's ticker info), so the sector and
/// country breakdowns cover every stock, not only the companies in the built-in table. Asked once per stock and kept
/// on the device; the server itself asks Marketstack at most once a month per stock, for everyone.
/// Safe from any thread: sector and country lookups run on the main thread and in background work alike.
enum StockProfiles {
  private static let storeKey = "stockProfiles.v1"
  private static let lock = NSLock()
  nonisolated(unsafe) private static var loaded: [String: StockProfile] = {
    guard let data = UserDefaults.standard.data(forKey: storeKey),
          let saved = try? JSONDecoder().decode([String: StockProfile].self, from: data) else { return [:] }
    return saved
  }()
  nonisolated(unsafe) private static var asked: Set<String> = []

  static func profile(for symbol: String) -> StockProfile? {
    lock.withLock { loaded[symbol.uppercased()] }
  }

  /// Fetches the profiles not known yet. Returns true when anything new arrived, so a view can redraw.
  static func load(_ symbols: [String]) async -> Bool {
    let missing: Set<String> = lock.withLock {
      let missing = Set(symbols.map { $0.uppercased() }).filter { loaded[$0] == nil && !asked.contains($0) && MarketData.isSupported($0) }
      asked.formUnion(missing)
      return missing
    }
    guard !missing.isEmpty else { return false }
    var fetched: [String: StockProfile] = [:]
    for symbol in missing {
      if let profile = await QuoteService().profile(for: symbol) { fetched[symbol] = profile }
    }
    guard !fetched.isEmpty else { return false }
    let data: Data? = lock.withLock {
      loaded.merge(fetched) { _, new in new }
      return try? JSONEncoder().encode(loaded)
    }
    if let data { UserDefaults.standard.set(data, forKey: storeKey) }
    return true
  }
}

extension Sector {
  /// Marketstack's sector names (Morningstar-style, or the SEC's industry names) → the eleven standard sectors.
  init?(vendorName: String?) {
    guard let text = vendorName?.lowercased(), !text.isEmpty else { return nil }
    let pairs: [(String, Sector)] = [
      ("real estate", .realEstate), ("reit", .realEstate), ("utilit", .utilities), ("energy", .energy), ("oil", .energy),
      ("material", .materials), ("chemical", .materials), ("mining", .materials), ("steel", .materials),
      ("financ", .financials), ("bank", .financials), ("insur", .financials), ("health", .healthCare), ("pharma", .healthCare),
      ("biotech", .healthCare), ("medical", .healthCare), ("communication", .communication), ("telecom", .communication),
      ("media", .communication), ("entertainment", .communication), ("defensive", .consumerStaples), ("staples", .consumerStaples),
      ("food", .consumerStaples), ("beverage", .consumerStaples), ("cyclical", .consumerDiscretionary),
      ("discretionary", .consumerDiscretionary), ("retail", .consumerDiscretionary), ("auto", .consumerDiscretionary),
      ("technology", .technology), ("software", .technology), ("semiconductor", .technology), ("computer", .technology),
      ("electronic", .technology), ("industrial", .industrials), ("aerospace", .industrials), ("transport", .industrials),
    ]
    guard let match = pairs.first(where: { text.contains($0.0) }) else { return nil }
    self = match.1
  }
}
