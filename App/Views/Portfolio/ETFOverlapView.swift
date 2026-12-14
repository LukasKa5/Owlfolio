import SwiftData
import SwiftUI

/// Two funds, or your whole portfolio and a fund: how much of their money sits in the same companies, with every
/// holding compared. Both sides are chosen the same way, from one sheet with its search at the top; the result is a
/// navy card like Home's, then the exact companies: in both, only in the first, only in the second.
struct ETFOverlapView: View {
  enum Side: Hashable {
    case portfolio
    case fund(String)

    var title: String {
      switch self {
      case .portfolio: String(localized: "My Portfolio")
      case .fund(let symbol): symbol
      }
    }
  }

  private enum Picking: String, Identifiable {
    case left, right
    var id: String { rawValue }
  }

  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @State private var left: Side
  /// Empty until chosen when the comparison starts from a fund's page.
  @State private var right: Side?
  private var startsFromFund: Bool

  /// From a fund's page: that fund first and the second side left for the user. Otherwise the portfolio (or a world
  /// fund) against the S&P 500.
  init(start: String? = nil) {
    startsFromFund = start != nil
    _left = State(initialValue: start.map { .fund($0) } ?? .fund("VWCE.DE"))
    _right = State(initialValue: start == nil ? .fund("VOO") : nil)
  }
  @State private var result: ETFOverlap?
  @State private var isLoading = false
  @State private var failed = false
  @State private var picking: Picking?
  @State private var didSetUp = false
  @State private var expanded: Set<String> = []

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 24) {
        sides
        if isLoading {
          ProgressView().frame(maxWidth: .infinity, minHeight: 220)
        } else if right == nil {
          EmptyHint(systemImage: "square.on.square", text: "Choose what to compare \(left.title) with: another ETF, or your whole portfolio.")
        } else if let result, let right {
          summary(result, right: right)
          list(id: "both", title: "In Both", subtitle: "\(left.title) and \(right.title)", count: result.shared.count) {
            ForEach(rows(result.shared, id: "both")) { company in
              row(company.name, company.first, company.second, labels: (left.title, right.title))
            }
          }
          list(id: "first", title: "Only in \(left.title)", subtitle: nil, count: result.firstOnly.count) {
            ForEach(rows(result.firstOnly, id: "first")) { company in row(company.name, company.weight, nil) }
          }
          list(id: "second", title: "Only in \(right.title)", subtitle: nil, count: result.secondOnly.count) {
            ForEach(rows(result.secondOnly, id: "second")) { company in row(company.name, company.weight, nil) }
          }
        } else if failed {
          EmptyHint(systemImage: "exclamationmark.triangle", text: "Holdings for one of these aren't available yet.")
        }
        Text("Every holding each fund reports, and your positions today. Not investment advice.")
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
      }
      .padding(20)
      .dipwiseReadableColumn()
      .frame(maxWidth: .infinity)
    }
    .background(Palette.canvas)
    .navigationTitle("ETF Overlap")
    .navigationBarTitleDisplayMode(.inline)
    .dipwiseSheet(item: $picking) { target in
      ETFPickerSheet(allowsPortfolio: holdings.contains(where: \.isOwned),
                     current: target == .left ? left : right) { side in
        if target == .left { left = side } else { right = side }
      }
    }
    .onAppear {
      guard !didSetUp else { return }
      didSetUp = true
      if !startsFromFund && holdings.contains(where: \.isOwned) { left = .portfolio; right = .fund("VOO") }
      if startsFromFund && right == nil { picking = .right }
      #if DEBUG
      // Development only: `-overlapPair VWCE.DE,VOO` opens on that pair, for screenshots.
      let arguments = ProcessInfo.processInfo.arguments
      if let index = arguments.firstIndex(of: "-overlapPair"), arguments.indices.contains(index + 1) {
        let pair = arguments[index + 1].split(separator: ",").map(String.init)
        let side = { (name: String) -> Side in name == "portfolio" ? .portfolio : .fund(name) }
        if pair.count == 2 { left = side(pair[0]); right = side(pair[1]); picking = nil }
      }
      #endif
    }
    // The portfolio side waits for its prices: opened right at launch, it would otherwise compare an empty portfolio
    // and say the holdings aren't available. It runs again once every owned stock has a price.
    .task(id: "\(left.title)|\(right?.title ?? "")|\(portfolioPricesReady)") { await compare() }
  }

  // MARK: Pieces

  /// Both sides as two rows in one card, each opening the same chooser.
  private var sides: some View {
    VStack(spacing: 0) {
      Button { picking = .left } label: { sideRow(left, caption: String(localized: "Compare")) }
        .buttonStyle(.plain)
      Divider().padding(.leading, 68)
      Button { picking = .right } label: {
        if let right {
          sideRow(right, caption: String(localized: "With"))
        } else {
          HStack(spacing: 12) {
            Image(systemName: "plus")
              .font(.headline)
              .foregroundStyle(Palette.buy)
              .frame(width: 40, height: 40)
              .background(Palette.buy.opacity(0.12), in: .circle)
            VStack(alignment: .leading, spacing: 2) {
              Text("With").font(.caption).foregroundStyle(Palette.secondaryText)
              Text("Choose an ETF").font(.headline).foregroundStyle(Palette.buy)
            }
            Spacer(minLength: 8)
            DisclosureChevron()
          }
          .padding(.horizontal, 16)
          .padding(.vertical, 12)
          .contentShape(.rect)
        }
      }
      .buttonStyle(.plain)
    }
    .cardStyle()
  }

  private func sideRow(_ side: Side, caption: String) -> some View {
    HStack(spacing: 12) {
      switch side {
      case .portfolio:
        Image(systemName: "briefcase.fill")
          .font(.title3)
          .foregroundStyle(Palette.buy)
          .frame(width: 40, height: 40)
      case .fund(let symbol):
        TickerBadge(symbol: symbol, size: 40)
      }
      VStack(alignment: .leading, spacing: 2) {
        Text(caption)
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
        Text(side.title)
          .font(.headline)
      }
      Spacer(minLength: 8)
      DisclosureChevron()
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .contentShape(.rect)
    .accessibilityElement(children: .combine)
    .accessibilityHint("Choose another")
  }

  /// The result like Home's card: navy, the big number, one sentence, and the three counts as tiles.
  private func summary(_ result: ETFOverlap, right: Side) -> some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(alignment: .leading, spacing: 4) {
        // What the number means, said plainly: overlap is by weight, not by how many companies match.
        Text("Overlap, by weight")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.white.opacity(0.8))
        Text(result.overlap, format: .percent.precision(.fractionLength(0)))
          .heroNumber()
          .contentTransition(.numericText(value: result.overlap))
        Text("\(result.overlap.formatted(.percent.precision(.fractionLength(0)))) of the money sits in the same companies, even when only a few of them match.")
          .font(.subheadline)
          .foregroundStyle(.white.opacity(0.85))
          .fixedSize(horizontal: false, vertical: true)
        Text(verdict(result.overlap))
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.white)
          .fixedSize(horizontal: false, vertical: true)
      }
      HStack(spacing: 10) {
        HeroStatTile(stat: HeroStat(value: result.shared.count.formatted(), label: String(localized: "In both"), systemImage: "circle.lefthalf.filled", tint: Palette.buy))
        HeroStatTile(stat: HeroStat(value: result.onlyFirst.formatted(), label: left.title, systemImage: "arrow.left", tint: .white))
        HeroStatTile(stat: HeroStat(value: result.onlySecond.formatted(), label: right.title, systemImage: "arrow.right", tint: .white))
      }
    }
    .foregroundStyle(.white)
    .padding(20)
    .frame(maxWidth: .infinity, alignment: .leading)
    .heroCardStyle()
    .environment(\.colorScheme, .dark)
    .animation(.smooth, value: result.overlap)
  }

  private func verdict(_ overlap: Double) -> LocalizedStringKey {
    switch overlap {
    case 0.6...: "Mostly the same companies. Owning both adds little spread."
    case 0.3..<0.6: "A big overlap. Check you want both."
    default: "Little overlap. They spread your money well."
    }
  }

  private func rows<T: Identifiable>(_ all: [T], id: String) -> [T] {
    expanded.contains(id) ? all : Array(all.prefix(10))
  }

  /// A section of companies in the app's card, the first ten, the rest one tap away.
  @ViewBuilder
  private func list(id: String, title: LocalizedStringKey, subtitle: LocalizedStringKey?, count: Int, @ViewBuilder content: () -> some View) -> some View {
    if count > 0 {
      VStack(alignment: .leading, spacing: 14) {
        SectionHeader(title: title, subtitle: subtitle) { EmptyView() }
        LazyVStack(spacing: 0) { content() }
          .cardStyle()
        if count > 10 {
          ShowAllButton(isExpanded: Binding {
            expanded.contains(id)
          } set: { isOpen in
            if isOpen { expanded.insert(id) } else { expanded.remove(id) }
          })
        }
      }
    }
  }

  /// One company, laid out like a watchlist row: its logo, ticker and name, the weights on the right. A company
  /// Owlfolio knows opens its stock page.
  @ViewBuilder
  private func row(_ name: String, _ first: Double, _ second: Double?, labels: (String, String)? = nil) -> some View {
    let symbol = CompanyLookup.symbol(for: name)
    let content = HStack(spacing: 12) {
      if let symbol {
        TickerBadge(symbol: symbol, size: 40)
      } else {
        Text(String(name.companyShortName.prefix(1)))
          .font(.headline)
          .foregroundStyle(Palette.secondaryText)
          .frame(width: 40, height: 40)
          .background(Palette.secondaryText.opacity(0.12), in: .rect(cornerRadius: 10, style: .continuous))
      }
      VStack(alignment: .leading, spacing: 2) {
        Text(symbol ?? name.companyShortName)
          .font(.headline)
          .lineLimit(2)
        if symbol != nil {
          Text(name.companyShortName)
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
            .lineLimit(1)
        }
      }
      Spacer(minLength: 8)
      if let second, let labels {
        // In both: the side's name on the left, its weight on the right, each pair on one line, in neat columns.
        Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 4) {
          GridRow {
            tag(labels.0, color: Palette.buy)
            percent(first).gridColumnAlignment(.trailing)
          }
          GridRow {
            tag(labels.1, color: Palette.throughFunds)
            percent(second)
          }
        }
        .fixedSize()
      } else {
        Text(first, format: .percent.precision(.fractionLength(2)))
          .font(.headline.monospacedDigit())
          .fixedSize()
      }
      if symbol != nil { DisclosureChevron() }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .contentShape(.rect)
    VStack(spacing: 0) {
      if let symbol {
        NavigationLink(value: StockRoute(symbol: symbol)) { content }
          .buttonStyle(.plain)
          .accessibilityHint("Opens the stock")
      } else {
        content.accessibilityElement(children: .combine)
      }
      Divider().padding(.leading, 68)
    }
  }

  private func percent(_ value: Double) -> some View {
    Text(value, format: .percent.precision(.fractionLength(2)))
      .font(.subheadline.weight(.semibold).monospacedDigit())
      .lineLimit(1)
      .fixedSize()
  }

  /// The side's name in a small tag of its color.
  private func tag(_ label: String, color: Color) -> some View {
    Text(label)
      .font(.caption2.weight(.bold))
      .lineLimit(1)
      .foregroundStyle(color)
      .padding(.horizontal, 7)
      .padding(.vertical, 2)
      .background(color.opacity(0.14), in: .capsule)
      .fixedSize()
  }

  // MARK: Loading

  private func holdings(for side: Side) async -> ETFHoldings? {
    switch side {
    case .fund(let symbol): return await QuoteService().holdings(for: symbol)
    case .portfolio: return await portfolioHoldings()
    }
  }

  /// The portfolio as if it were a fund: every company it owns, directly or through its ETFs, by share of the money.
  private func portfolioHoldings() async -> ETFHoldings? {
    let summary = PortfolioSummary(holdings: holdings, quotes: quotes.quotes, baseCurrency: quotes.baseCurrency, convert: quotes.toBase)
    let funds = summary.positions.filter { $0.quote.assetType.uppercased() == "ETF" }.map(\.holding.symbol)
    var loaded: [String: ETFHoldings] = [:]
    for symbol in funds { loaded[symbol] = await QuoteService().holdings(for: symbol) }
    let positions = summary.positions.map { ($0.holding.symbol, $0.quote.name, $0.weight, $0.quote.assetType.uppercased() == "ETF") }
    if let exposure = Exposure.make(positions: positions, holdings: loaded) {
      return ETFHoldings(symbol: "portfolio", basedOn: nil, asOf: nil,
                         holdings: exposure.companies.map { ETFHoldings.Company(name: $0.name, isin: nil, weight: $0.total) }, countries: [])
    }
    let direct = summary.positions.filter { $0.quote.assetType.uppercased() != "ETF" }
    guard !direct.isEmpty else { return nil }
    return ETFHoldings(symbol: "portfolio", basedOn: nil, asOf: nil,
                       holdings: direct.map { ETFHoldings.Company(name: $0.quote.name, isin: nil, weight: $0.weight) }, countries: [])
  }

  private var portfolioPricesReady: Bool {
    let owned = holdings.filter(\.isOwned)
    return !owned.isEmpty && owned.allSatisfy { quotes[$0.symbol] != nil }
  }

  private func compare() async {
    guard let right, left != right else { result = nil; return }
    if (left == .portfolio || right == .portfolio) && !portfolioPricesReady && holdings.contains(where: \.isOwned) {
      isLoading = true
      return
    }
    isLoading = true
    failed = false
    expanded = []
    async let a = holdings(for: left)
    async let b = holdings(for: right)
    let (first, second) = await (a, b)
    isLoading = false
    if let first, let second {
      withAnimation(.smooth) { result = ETFOverlap(first, second) }
    } else {
      result = nil
      failed = true
    }
  }
}

/// Choosing a side: the portfolio (for the first side), the person's own ETFs, popular ones, and the search for any
/// ETF in the market data at the top, always showing.
private struct ETFPickerSheet: View {
  var allowsPortfolio: Bool
  var current: ETFOverlapView.Side?
  var choose: (ETFOverlapView.Side) -> Void
  @Environment(\.dismiss) private var dismiss
  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @State private var query = ""
  @State private var results: [SymbolMatch] = []
  @State private var isSearching = false

  private static let popular: [(String, String)] = [
    ("VWCE.DE", "Vanguard FTSE All-World"), ("EUNL.DE", "iShares Core MSCI World"), ("SXR8.DE", "iShares Core S&P 500"),
    ("EQQQ.DE", "Invesco Nasdaq-100"), ("VOO", "Vanguard S&P 500"), ("QQQ", "Invesco QQQ"), ("VT", "Vanguard Total World"),
    ("SCHD", "Schwab US Dividend Equity"), ("VTI", "Vanguard Total Stock Market"),
  ]

  var body: some View {
    NavigationStack {
      List {
        Group {
          if query.isEmpty {
            if allowsPortfolio {
              Section {
                row(symbol: nil, name: String(localized: "Everything you own"), side: .portfolio)
              }
            }
            let own = holdings.filter { quotes[$0.symbol]?.assetType.uppercased() == "ETF" }
            if !own.isEmpty {
              Section("Your ETFs") {
                ForEach(own) { row(symbol: $0.symbol, name: $0.name, side: .fund($0.symbol)) }
              }
            }
            Section("Popular") {
              ForEach(Self.popular, id: \.0) { row(symbol: $0.0, name: $0.1, side: .fund($0.0)) }
            }
          } else if results.isEmpty && !isSearching {
            ContentUnavailableView.search(text: query)
          } else {
            ForEach(results) { row(symbol: $0.symbol, name: $0.name, side: .fund($0.symbol)) }
          }
        }
        .dipwiseRows()
      }
      .dipwiseListStyle()
      .overlay { if isSearching && results.isEmpty { ProgressView() } }
      .searchable(text: $query, placement: .dipwiseDrawer, prompt: "Search any ETF")
      .task(id: query) { await search() }
      .navigationTitle("Choose an ETF")
      .navigationBarTitleDisplayMode(.inline)
      .dipwiseSheetClose { dismiss() }
      .dipwiseSheetBars()
    }
  }

  private func row(symbol: String?, name: String, side: ETFOverlapView.Side) -> some View {
    Button {
      choose(side)
      dismiss()
    } label: {
      HStack(spacing: 12) {
        if let symbol {
          TickerBadge(symbol: symbol, size: 36)
        } else {
          Image(systemName: "briefcase.fill").font(.title3).foregroundStyle(Palette.buy).frame(width: 36)
        }
        VStack(alignment: .leading, spacing: 2) {
          Text(symbol ?? String(localized: "My Portfolio")).font(.headline)
          Text(name).font(.subheadline).foregroundStyle(Palette.secondaryText).lineLimit(1)
        }
        Spacer(minLength: 8)
        if side == current {
          Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(.tint).accessibilityLabel("Selected")
        }
      }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
  }

  private func search() async {
    let text = query.trimmingCharacters(in: .whitespaces)
    guard text.count >= 2 else { results = []; return }
    try? await Task.sleep(for: .milliseconds(300))
    guard !Task.isCancelled else { return }
    isSearching = true
    defer { isSearching = false }
    results = ((try? await QuoteService().search(text)) ?? []).filter { $0.type.uppercased().contains("ETF") }
  }
}

/// The ticker for a company named in a fund filing ("META PLATFORMS INC" → META), from the well-known names.
enum CompanyLookup {
  private static let index: [(name: String, symbol: String)] = CompanyDirectory.names
    .filter { ($0.key == "BRK.B" || !$0.key.contains(".")) && !["VOO", "SPY", "IVV", "QQQ", "VTI", "VT", "SCHD", "VUG", "GOOG"].contains($0.key) }
    .map { (Exposure.normalized($0.value), $0.key) }
    .sorted { $0.name.count > $1.name.count }

  static func symbol(for company: String) -> String? {
    let name = Exposure.normalized(company)
    if let exact = index.first(where: { $0.name == name }) { return exact.symbol }
    // "META PLATFORMS" is Meta: the known name as the filing's first words.
    return index.first { name.hasPrefix($0.name + " ") }?.symbol
  }
}
