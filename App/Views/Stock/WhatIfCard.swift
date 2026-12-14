import SwiftData
import SwiftUI

/// What buying in the zone would do, before it happens: how many shares, what it costs, the new average price, how
/// big the stock becomes in the portfolio, and the cash left. Priced at the middle of the buy zone.
struct WhatIfCard: View {
  var holding: Holding
  var quote: Quote
  /// The buy zone, when there is one; without it the card prices the buy at today's price.
  var zone: AlertRule?
  @Query private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @AppStorage(AlertSettings.cashBalanceKey) private var cash = 0.0
  @State private var shares = 0.0

  private var price: Double {
    guard let zone else { return quote.price }
    return zone.kind == .buyZone ? (zone.lower + zone.upper) / 2 : zone.lower
  }
  private var cost: Double { shares * price }

  private var summary: PortfolioSummary {
    PortfolioSummary(holdings: holdings, quotes: quotes.quotes, baseCurrency: quotes.baseCurrency, convert: quotes.toBase)
  }

  private func base(_ amount: Double) -> Double { quotes.toBase(amount, from: quote.currency) ?? amount }

  var body: some View {
    let summary = summary
    // Everything at today's market value, from the same prices on both sides of the fraction: the stock's own value is
    // taken from the portfolio total it's part of, and the new shares join both at today's price. A share can then
    // never pass 100%, even with one stock, a zone below today's price, or a quote newer than the portfolio's.
    let total = summary.totalValue
    let mine = summary.positions.first { $0.holding.symbol == holding.symbol }?.value ?? 0
    let added = base(cost)
    let bought = base(shares * quote.price)
    let before = total > 0 ? min(1, mine / total) : 0
    let after = total + bought > 0 ? min(1, max(0, (mine + bought) / (total + bought))) : 0
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "What If You Buy",
                    subtitle: LocalizedStringKey(zone == nil ? String(localized: "At today's price, \(quote.formatted(price))")
                                                             : String(localized: "At the middle of your buy zone, \(quote.formatted(price))"))) { EmptyView() }
      VStack(spacing: 0) {
        // One share at least: a buy of nothing isn't a buy.
        Stepper(value: $shares, in: 1...max(10_000, shares), step: 1) {
          HStack {
            Text("Shares to buy")
            Spacer()
            Text(shares, format: .number.precision(.fractionLength(0...4)))
              .font(.headline.monospacedDigit())
          }
        }
        .padding(16)
        Divider().padding(.leading, 16)
        row("Costs", quote.formatted(cost))
        if holding.shares > 0, holding.averageCost > 0 {
          let average = (holding.shares * holding.averageCost + cost) / (holding.shares + shares)
          row("New average price", quote.formatted(average), detail: quote.formatted(holding.averageCost))
        }
        row("Share of your portfolio", after.formatted(.percent.precision(.fractionLength(1))),
            detail: before.formatted(.percent.precision(.fractionLength(1))), isLast: cash <= 0)
        if cash > 0 {
          let left = cash - added
          row("Cash left", left.formatted(.currency(code: quotes.baseCurrency)), isWarning: left < 0, isLast: true)
        }
      }
      .cardStyle()
      .animation(.snappy, value: shares)
    }
    .sensoryFeedback(.selection, trigger: shares)
    .onAppear {
      guard shares < 1 else { return }
      // The zone's budget, as whole shares at this price; one share when there's no budget.
      let budget = holding.buyZone?.budget ?? 0
      shares = budget > 0 && price > 0 ? max(1, (budget / price).rounded(.down)) : 1
    }
  }

  /// One line: the label, and the value, with what it was before in small type when it changes something.
  private func row(_ title: LocalizedStringKey, _ value: String, detail: String? = nil, isWarning: Bool = false, isLast: Bool = false) -> some View {
    VStack(spacing: 0) {
      HStack(alignment: .firstTextBaseline) {
        Text(title)
          .foregroundStyle(Palette.secondaryText)
        Spacer()
        if let detail, detail != value {
          Text(detail)
            .font(.caption.monospacedDigit())
            .foregroundStyle(Palette.secondaryText)
            .strikethrough()
          Image(systemName: "arrow.right")
            .font(.caption2)
            .foregroundStyle(Palette.secondaryText)
            .accessibilityHidden(true)
        }
        Text(value)
          .font(.headline.monospacedDigit())
          .foregroundStyle(isWarning ? Palette.loss : .primary)
          .contentTransition(.numericText())
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 12)
      .accessibilityElement(children: .combine)
      // A line between rows only, never under the last one, where the card's own edge ends it.
      if !isLast { Divider().padding(.leading, 16) }
    }
  }
}
