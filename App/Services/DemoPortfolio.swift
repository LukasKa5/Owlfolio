#if DEBUG
import Foundation
import SwiftData

/// Development only: `-demoPortfolio` replaces everything with the demo portfolio used for App Store screenshots,
/// with buy zones and a few logged decisions so every screen has realistic content.
enum DemoPortfolio {
  static var isRequested: Bool { ProcessInfo.processInfo.arguments.contains("-demoPortfolio") || isShowcase }

  /// Settings › Developer › Showcase Mode: the whole app filled in, every Pro feature on and the Flock busy, in a
  /// store of its own, so the person's real portfolio is never touched and comes back when it's turned off.
  static let showcaseKey = "developer.showcaseMode"
  static var isShowcase: Bool { UserDefaults.standard.bool(forKey: showcaseKey) }

  /// Prices on the frozen screenshot day (October 13, 2026), so average costs give the same returns every time.
  private static let holdings: [(String, String, Double, Double)] = [
    ("NVDA", "NVIDIA Corporation", 120, 141.06), ("AAPL", "Apple Inc.", 60, 210.66), ("AMZN", "Amazon.com, Inc.", 50, 159.62),
    ("GOOGL", "Alphabet Inc.", 40, 218.38), ("MSFT", "Microsoft Corporation", 30, 335.46), ("VOO", "Vanguard S&P 500 ETF", 25, 441.69),
    ("META", "Meta Platforms, Inc.", 12, 470.68), ("TSLA", "Tesla, Inc.", 10, 231.62),
  ]
  private static let zones: [(String, Double, Double)] = [
    ("AMZN", 236.20, 249.30), ("NVDA", 206.35, 217.80), ("AAPL", 306.30, 323.35), ("META", 668.65, 705.80),
  ]
  /// Where the demo investor would take some profit.
  private static let sellZones: [(String, Double, Double)] = [("NVDA", 255.00, 268.00), ("MSFT", 585.00, 600.00)]

  @MainActor
  static func install(in context: ModelContext) {
    guard isRequested else { return }
    for holding in (try? context.fetch(FetchDescriptor<Holding>())) ?? [] { context.delete(holding) }
    var bySymbol: [String: Holding] = [:]
    // `-demoStocksOnly` leaves the ETF out, for the ETF Overlap screenshot: individual stocks against an index.
    let stocksOnly = ProcessInfo.processInfo.arguments.contains("-demoStocksOnly")
    // `-demoBroad` adds six more companies, a typical stock picker's spread, for the ETF Overlap screenshot.
    let broad: [(String, String, Double, Double)] = ProcessInfo.processInfo.arguments.contains("-demoBroad") ? [
      ("AVGO", "Broadcom Inc.", 20, 150), ("COST", "Costco Wholesale Corporation", 8, 850), ("NFLX", "Netflix, Inc.", 40, 95),
      ("JPM", "JPMorgan Chase & Co.", 25, 220), ("V", "Visa Inc.", 20, 300), ("KO", "The Coca-Cola Company", 60, 62),
    ] : []
    for (index, item) in (holdings + broad).enumerated() where !(stocksOnly && item.0 == "VOO") {
      let holding = Holding(symbol: item.0, name: item.1, shares: item.2, averageCost: item.3)
      holding.addedAt = .now.addingTimeInterval(-Double(200 - index) * 86_400)
      context.insert(holding)
      bySymbol[item.0] = holding
    }
    // NVDA with its whole history, buys, a sell and fees, so the ledger, realized gain and money-weighted return show.
    if let nvda = bySymbol["NVDA"] {
      func day(_ text: String) -> Date { (try? Date(text + "T15:00:00Z", strategy: .iso8601)) ?? .now }
      nvda.purchases = [
        Holding.Purchase(date: day("2024-02-12"), shares: 80, price: 120, fee: 4.95),
        Holding.Purchase(date: day("2024-11-18"), shares: 70, price: 150, fee: 4.95),
        Holding.Purchase(date: day("2025-08-04"), shares: 30, price: 178, kind: .sell, fee: 4.95),
      ]
    }
    // `-alsoWatch SAP.DE` adds one more stock to watch, such as a European listing.
    let arguments = ProcessInfo.processInfo.arguments
    if let index = arguments.firstIndex(of: "-alsoWatch"), arguments.indices.contains(index + 1) {
      context.insert(Holding(symbol: arguments[index + 1], name: arguments[index + 1], shares: 0, averageCost: 0))
    }
    for zone in zones {
      let alert = PriceAlert(rule: AlertRule(kind: .buyZone, lower: zone.1, upper: zone.2), priceAtCreation: zone.2 * 1.08)
      alert.holding = bySymbol[zone.0]
      context.insert(alert)
    }
    for zone in sellZones {
      let alert = PriceAlert(rule: AlertRule(kind: .sellZone, lower: zone.1, upper: zone.2), priceAtCreation: zone.1 * 0.9)
      alert.holding = bySymbol[zone.0]
      context.insert(alert)
    }
    // No made-up history: alerts that fire show up the moment the prices say so, with the real date and price.
    try? context.save()
  }
}
#endif
