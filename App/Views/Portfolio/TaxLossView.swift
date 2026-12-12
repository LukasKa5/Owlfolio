import SwiftData
import SwiftUI

/// Positions worth less than they cost, the biggest loss first, with the total. Before the year ends, selling one can
/// offset taxes on gains elsewhere, so this is where people look in November and December. Information, not tax advice:
/// the rules differ by country.
struct TaxLossView: View {
  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes

  private var summary: PortfolioSummary {
    PortfolioSummary(holdings: holdings, quotes: quotes.quotes, baseCurrency: quotes.baseCurrency, convert: quotes.toBase)
  }

  private var losers: [PortfolioSummary.Position] {
    summary.positions.filter { $0.cost > 0 && $0.value < $0.cost }.sorted { $0.value - $0.cost < $1.value - $1.cost }
  }

  private func money(_ value: Double) -> String { value.formatted(.currency(code: quotes.baseCurrency)) }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 22) {
        let total = losers.reduce(0) { $0 + ($1.value - $1.cost) }
        VStack(spacing: 8) {
          Text(losers.isEmpty ? money(0) : money(total))
            .heroNumber()
            .foregroundStyle(losers.isEmpty ? AnyShapeStyle(.primary) : AnyShapeStyle(Palette.loss))
          Text(losers.isEmpty ? "Nothing in your portfolio is below what you paid." : "in losses you haven't realized yet, across ^[\(losers.count) position](inflect: true)")
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
            .multilineTextAlignment(.center)
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .cardStyle()

        if !losers.isEmpty {
          VStack(spacing: 0) {
            ForEach(Array(losers.enumerated()), id: \.element.id) { index, position in
              NavigationLink(value: StockRoute(symbol: position.holding.symbol)) {
                HStack(spacing: 12) {
                  TickerBadge(symbol: position.holding.symbol, size: 40)
                  VStack(alignment: .leading, spacing: 2) {
                    Text(position.holding.symbol)
                      .font(.headline)
                      .fixedSize()
                    Text("Cost \(money(position.cost)) · now \(money(position.value))")
                      .font(.caption)
                      .foregroundStyle(Palette.secondaryText)
                      .fixedSize(horizontal: false, vertical: true)
                  }
                  Spacer(minLength: 8)
                  VStack(alignment: .trailing, spacing: 2) {
                    Text(money(position.value - position.cost))
                      .font(.headline.monospacedDigit())
                      .fixedSize()
                      .foregroundStyle(Palette.loss)
                    if let change = position.totalReturn {
                      ChangeBadge(change: change).font(.caption)
                    }
                  }
                  DisclosureChevron()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .contentShape(.rect)
              }
              .buttonStyle(.plain)
              if index < losers.count - 1 { Divider().padding(.leading, 68) }
            }
          }
          .cardStyle()
        }

        VStack(alignment: .leading, spacing: 10) {
          Label("Good to know", systemImage: "lightbulb.fill")
            .font(.headline)
            .foregroundStyle(Palette.amberText)
          Text("Selling a position at a loss before the year ends can offset taxes on gains you've taken. Rules differ by country: in Germany, losses on shares only offset gains on shares; in the US, buying the same stock back within 30 days cancels the loss (the wash-sale rule). Ask a tax advisor before you sell.")
            .font(.subheadline)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()

        Text("Based on your average cost and today's price, in your currency. Not tax or investment advice.")
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
      }
      .padding(20)
      .dipwiseReadableColumn()
      .frame(maxWidth: .infinity)
    }
    .background(Palette.canvas)
    .navigationTitle("Tax-Loss Check")
    .navigationBarTitleDisplayMode(.inline)
  }
}
