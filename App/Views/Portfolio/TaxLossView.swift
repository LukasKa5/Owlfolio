import SwiftData
import SwiftUI

/// Positions worth less than they cost, the biggest loss first, with the total. Before the year ends, selling one can
/// offset taxes on gains elsewhere, so this is where people look in November and December. Information, not tax advice:
/// the rules differ by country.
struct TaxLossView: View {
  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  /// German rules (allowance, loss pots, ETF exemption): on for people in Germany, and anyone can switch them on.
  @AppStorage("tax.germanRules") private var germanRules = Locale.current.region?.identifier == "DE"
  /// Filed jointly: €2,000 allowance instead of €1,000.
  @AppStorage("tax.joint") private var joint = false
  private let year = Calendar.current.component(.year, from: .now)

  /// The allowance is set in euros; shown in the portfolio's currency like everything else here.
  private var allowanceInBase: Double {
    let euros: Double = joint ? 2_000 : 1_000
    return quotes.toBase(euros, from: "EUR") ?? euros
  }

  private var taxYear: TaxYear {
    TaxYear.make(year: year, holdings: holdings, quotes: quotes.quotes, allowance: allowanceInBase) { amount, currency in
      quotes.toBase(amount, from: currency)
    }
  }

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
        taxYearSection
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
    .navigationTitle("Taxes")
    .navigationBarTitleDisplayMode(.inline)
  }

  // MARK: Tax year

  /// This year at a glance: what's been realized and received, and with German rules, how much of the allowance is
  /// used and what tax is likely due. Then earlier years' realized results.
  private var taxYearSection: some View {
    let tax = taxYear
    let past = TaxYear.years(in: holdings).filter { $0 < year }.prefix(4)
    return VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Your \(String(year)) Tax Year", subtitle: germanRules ? "Germany: allowance, loss pots and ETF exemption" : "What you've realized and received this year")
      VStack(alignment: .leading, spacing: 18) {
        if germanRules {
          allowanceGauge(tax)
          Divider()
        }
        VStack(spacing: 10) {
          taxRow("Gains on stocks", tax.shareGains, signed: true)
          taxRow(germanRules ? "Gains on ETFs (partly tax-free)" : "Gains on ETFs", tax.fundGains, signed: true)
          taxRow("Dividends received", tax.dividends, signed: false)
          if germanRules {
            Divider()
            taxRow("Likely tax", tax.estimatedTax > 0 ? -tax.estimatedTax : 0, signed: false, emphasized: true)
            if tax.shareLossCarried < 0 {
              Text("\(money(-tax.shareLossCarried)) in stock losses can only offset stock gains. They carry over to next year.")
                .font(.caption)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
        }
        if germanRules {
          Toggle("Filed jointly (€2,000 allowance)", isOn: $joint.animation(.smooth))
            .font(.subheadline)
            .tint(Palette.buy)
        }
        if !past.isEmpty {
          Divider()
          VStack(alignment: .leading, spacing: 8) {
            Text("Realized in earlier years")
              .font(.subheadline.weight(.semibold))
            ForEach(Array(past), id: \.self) { earlier in
              let result = TaxYear.make(year: earlier, holdings: holdings, quotes: quotes.quotes, allowance: 0) { quotes.toBase($0, from: $1) }
              taxRow(LocalizedStringKey(String(earlier)), result.shareGains + result.fundGains, signed: true)
            }
          }
        }
      }
      .padding(18)
      .frame(maxWidth: .infinity, alignment: .leading)
      .cardStyle()
      Toggle("Use German tax rules", isOn: $germanRules.animation(.smooth))
        .font(.subheadline)
        .tint(Palette.buy)
        .padding(.horizontal, 4)
      Text("Only sells you've entered as transactions count. Equity ETFs count at 70 percent, and tax is 25 percent plus solidarity surcharge, without church tax or the advance lump sum (Vorabpauschale) on accumulating ETFs. Estimates in your currency, not tax advice.")
        .font(.caption)
        .foregroundStyle(Palette.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  /// The allowance as a bar that fills up with this year's taxable income, the amount left beside it.
  private func allowanceGauge(_ tax: TaxYear) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .firstTextBaseline) {
        VStack(alignment: .leading, spacing: 2) {
          Text("Allowance left")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Palette.secondaryText)
          Text(money(tax.allowanceLeft))
            .font(.title.bold().monospacedDigit())
            .foregroundStyle(tax.allowanceLeft > 0 ? Palette.green : Palette.amberText)
            .contentTransition(.numericText())
        }
        Spacer()
        Text("\(money(tax.allowanceUsed)) of \(money(tax.allowance)) used")
          .font(.caption.weight(.semibold).monospacedDigit())
          .foregroundStyle(Palette.secondaryText)
      }
      ProgressView(value: tax.allowanceUsed, total: tax.allowance)
        .tint(tax.allowanceLeft > 0 ? Palette.green : Palette.amber)
      Text(tax.allowanceLeft > 0
           ? "Gains and dividends up to this amount stay tax-free this year, if your bank has your exemption order (Freistellungsauftrag)."
           : "Your allowance is used up. Further gains and dividends are taxed at the flat rate of about 26 percent.")
        .font(.caption)
        .foregroundStyle(Palette.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
    }
    .accessibilityElement(children: .combine)
  }

  private func taxRow(_ title: LocalizedStringKey, _ value: Double, signed: Bool, emphasized: Bool = false) -> some View {
    HStack {
      Text(title)
        .font(emphasized ? .subheadline.weight(.semibold) : .subheadline)
      Spacer()
      Text((signed && value > 0 ? "+" : "") + money(value))
        .font(.subheadline.weight(emphasized ? .bold : .semibold).monospacedDigit())
        .foregroundStyle(signed ? (value > 0 ? Palette.gain : value < 0 ? Palette.loss : .primary) : (value < 0 ? Palette.loss : .primary))
    }
    .accessibilityElement(children: .combine)
  }
}
