import Foundation
import Observation
import SwiftUI
import WidgetKit

/// Latest prices and exchange rates for everything the user follows, cached for offline launches and widgets.
@MainActor
@Observable
final class QuoteStore {
  private(set) var quotes: [String: Quote]
  private(set) var isRefreshing = false
  private(set) var lastError: Error?
  private(set) var baseCurrency = AlertSettings.baseCurrency {
    didSet { Quote.displayConversion.update(base: baseCurrency, rates: rates) }
  }
  /// Units of base currency per unit of each quote currency.
  private(set) var rates: [String: Double] = [:] {
    didSet { Quote.displayConversion.update(base: baseCurrency, rates: rates) }
  }
  /// Today's five-minute prices, loaded on demand for 1D charts.
  private(set) var intraday: [String: IntradaySeries] = [:]
  private let service = QuoteService()

  init() {
    quotes = TargetSnapshotStore.loadQuotes()
  }

  subscript(symbol: String) -> Quote? { quotes[symbol] }

  var lastUpdated: Date? { quotes.values.map(\.updatedAt).max() }

  func refresh(symbols: [String]) async {
    guard !symbols.isEmpty else { return }
    isRefreshing = true
    defer { isRefreshing = false }
    let fresh = await service.quotes(for: symbols + [Benchmark.symbol])
    if let market = fresh[Benchmark.symbol] { Benchmark.quote = market }
    lastError = fresh.isEmpty ? QuoteService.QuoteError.noData : nil
    // Every screen reads quotes, so assigning an identical copy redrew the whole app once a minute.
    var merged = quotes
    merged.merge(fresh) { _, new in new }
    if merged != quotes {
      // New prices roll into place and charts glide to their new shape, instead of everything jumping at once.
      withAnimation(.smooth) { quotes = merged }
      TargetSnapshotStore.save(quotes: quotes)
      reloadPriceWidgets()
    }
    await refreshRates()
  }

  private var lastWidgetReload = Date.distantPast

  /// New prices reach the widgets right away, at most every five minutes. Reloads asked for by the app while it's
  /// open don't count against the widgets' own daily refresh budget.
  private func reloadPriceWidgets() {
    guard Date.now.timeIntervalSince(lastWidgetReload) > 5 * 60 else { return }
    lastWidgetReload = .now
    for kind in ["PortfolioWidget", "NearTargetsWidget", "StockPlanWidget", "OddsWidget"] {
      WidgetCenter.shared.reloadTimelines(ofKind: kind)
    }
  }

  func loadIntraday(symbols: [String]) async {
    await withTaskGroup(of: (String, IntradaySeries?).self) { group in
      for symbol in Set(symbols) {
        if let existing = intraday[symbol], Date.now.timeIntervalSince(existing.fetchedAt) < 120 { continue }
        group.addTask {
          let series = try? await QuoteService().intraday(for: symbol)
          return (symbol, series.map { IntradaySeries(values: $0.values, dates: $0.dates, fetchedAt: .now) })
        }
      }
      for await (symbol, series) in group {
        if let series { intraday[symbol] = series }
      }
    }
  }

  /// Keeps today's 5-minute bars loaded while a 1D chart is on screen: a stock whose bars didn't arrive (a slow or
  /// failed request, which used to leave the line half drawn until a manual refresh) is asked for again a few seconds
  /// later, and every stock is refreshed every two minutes. Ends when the view's task is cancelled.
  func keepIntradayFresh(symbols: [String]) async {
    var retries = 0
    while !Task.isCancelled {
      await loadIntraday(symbols: symbols)
      let missing = symbols.contains { intraday[$0] == nil }
      let wait: Duration = missing && retries < 4 ? .seconds(4) : .seconds(120)
      if missing { retries += 1 }
      try? await Task.sleep(for: wait)
    }
  }

  func store(_ quote: Quote) {
    quotes[quote.symbol] = quote
  }

  func setBaseCurrency(_ currency: String) async {
    baseCurrency = currency
    rates = [:]
    await refreshRates()
  }

  private func refreshRates() async {
    let currencies = Set(quotes.values.map(\.currency)).subtracting([baseCurrency]).subtracting(rates.keys)
    for currency in currencies {
      if let rate = await service.exchangeRate(from: currency, to: baseCurrency) {
        rates[currency] = rate
      }
    }
    // Widgets and the watch convert with the same rates, or they skip every stock not in the base currency.
    TargetSnapshotStore.save(rates: rates)
  }

  /// Converts an amount into the base currency, or returns nil while the rate is unknown.
  func toBase(_ amount: Double, from currency: String) -> Double? {
    if currency == baseCurrency { return amount }
    return rates[currency].map { amount * $0 }
  }

  func formatBase(_ amount: Double) -> String {
    amount.formatted(.currency(code: baseCurrency))
  }
}

/// What a 1D chart's loading task depends on: restarts when the chart switches to or from 1D or the stocks change.
struct IntradayKey: Hashable {
  var isIntraday: Bool
  var symbols: [String]
}

struct IntradaySeries {
  var values: [Double]
  var dates: [Date]
  var fetchedAt: Date
}
