import SwiftUI

/// On an ETF's page: what the fund actually holds. Its ten biggest companies with their weights, where its money is
/// by country, and a way into the ETF comparison, so a fund is never a black box.
struct ETFContentsSection: View {
  var symbol: String
  @State private var contents: ETFHoldings?
  @State private var isLoading = true
  @State private var showsAll = false

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "What's Inside", subtitle: subtitle) { EmptyView() }
      if let contents, !contents.holdings.isEmpty {
        companies(contents)
        if contents.countries.count > 1 { countries(contents) }
        // A row like Settings' and Home's: what it does, in words, and where it leads.
        NavigationLink(value: HomeScreen.etfCompare(symbol)) {
          HStack(spacing: 14) {
            Image(systemName: "square.on.square")
              .font(.title3.weight(.semibold))
              .foregroundStyle(Palette.buy)
              .frame(width: 44, height: 44)
              .background(Palette.buy.opacity(0.12), in: .circle)
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
              Text("Compare With Another ETF")
                .font(.headline)
              Text("See how much of \(symbol) another fund or your portfolio already holds.")
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            DisclosureChevron()
          }
          .padding(16)
          .contentShape(.rect)
          .cardStyle()
        }
        .buttonStyle(.plain)
      } else if isLoading {
        ProgressView()
          .frame(maxWidth: .infinity, minHeight: 120)
          .cardStyle()
      } else {
        Text("The holdings of \(symbol) aren't available yet.")
          .font(.subheadline)
          .foregroundStyle(Palette.secondaryText)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(16)
          .cardStyle()
      }
    }
    .task(id: symbol) {
      contents = await QuoteService().holdings(for: symbol)
      isLoading = false
    }
  }

  private var subtitle: LocalizedStringKey {
    guard let contents else { return "The companies this fund holds" }
    let top = contents.holdings.prefix(10).reduce(0) { $0 + $1.weight }
    return "Top \(min(10, contents.holdings.count)) make up \(top.formatted(.percent.precision(.fractionLength(0)))) of the fund"
  }

  private func companies(_ contents: ETFHoldings) -> some View {
    let sorted = contents.holdings.sorted { $0.weight > $1.weight }
    let shown = showsAll ? sorted : Array(sorted.prefix(10))
    let largest = sorted.first?.weight ?? 1
    return VStack(spacing: 0) {
      // The same rows as the ETF comparison: logo, ticker and name, the weight on the right; known companies open.
      ForEach(Array(shown.enumerated()), id: \.element.name) { index, company in
        let symbol = CompanyLookup.symbol(for: company.name)
        let row = HStack(spacing: 12) {
          if let symbol {
            TickerBadge(symbol: symbol, size: 40)
          } else {
            Text(String(company.name.companyShortName.prefix(1)))
              .font(.headline)
              .foregroundStyle(Palette.secondaryText)
              .frame(width: 40, height: 40)
              .background(Palette.secondaryText.opacity(0.12), in: .rect(cornerRadius: 10, style: .continuous))
          }
          VStack(alignment: .leading, spacing: 2) {
            Text(symbol ?? company.name.companyShortName)
              .font(.headline)
              .lineLimit(1)
            if symbol != nil {
              Text(company.name.companyShortName)
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
                .lineLimit(1)
            }
          }
          Spacer(minLength: 8)
          Text(company.weight, format: .percent.precision(.fractionLength(2)))
            .font(.headline.monospacedDigit())
          if symbol != nil { DisclosureChevron() }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(.rect)
        Group {
          if let symbol {
            NavigationLink(value: StockRoute(symbol: symbol)) { row }
              .buttonStyle(.plain)
              .accessibilityHint("Opens the stock")
          } else {
            row.accessibilityElement(children: .combine)
          }
        }
        if index != shown.count - 1 {
          Divider().padding(.leading, 68)
        }
      }
      if sorted.count > 10 {
        Divider()
        ShowAllButton(isExpanded: $showsAll)
      }
    }
    .cardStyle()
  }

  private func countries(_ contents: ETFHoldings) -> some View {
    let top = contents.countries.sorted { $0.weight > $1.weight }.prefix(5)
    return VStack(alignment: .leading, spacing: 10) {
      Text("Where the money is")
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Palette.secondaryText)
      ForEach(Array(top), id: \.code) { country in
        HStack {
          Text(Locale.current.localizedString(forRegionCode: country.code) ?? country.code)
            .font(.subheadline)
            .lineLimit(1)
          Spacer()
          Text(country.weight, format: .percent.precision(.fractionLength(1)))
            .font(.subheadline.weight(.semibold))
            .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
      }
    }
    .padding(16)
    .cardStyle()
  }
}
