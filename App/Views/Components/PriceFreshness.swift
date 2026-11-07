import SwiftUI

/// How fresh a stock's price is, said plainly under it: US stocks and ETFs refresh every 15 minutes while their
/// market is open; every other exchange shows its latest close, and its alerts are checked at that close.
struct PriceFreshness: View {
  var symbol: String
  var exchange: String

  var body: some View {
    Label {
      Text(text)
    } icon: {
      Image(systemName: MarketData.hasIntradayChart(symbol) ? "clock" : "moon.stars")
    }
    .font(.caption.weight(.semibold))
    .foregroundStyle(.white.opacity(0.7))
    .labelStyle(.titleAndIcon)
  }

  private var text: LocalizedStringKey {
    if MarketData.hasIntradayChart(symbol) { return "Updates every 15 minutes" }
    return exchange.isEmpty ? "Closing price · Alerts checked at the close" : "Closing price on \(exchange) · Alerts checked at the close"
  }
}
