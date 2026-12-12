import SwiftData
import SwiftUI

/// Search for a stock or ETF on any major exchange and start watching it.
struct AddStockView: View {
  var onAdded: (String) -> Void
  @Environment(\.dismiss) private var dismiss
  @Query private var holdings: [Holding]
  @State private var query = ""
  @State private var results: [SymbolMatch] = []
  @State private var isSearching = false
  @State private var searchFailed = false
  @State private var path: [SymbolMatch] = []
  @Environment(FlockService.self) private var flock
  @AppStorage("addStock.category.v2") private var category = Category.popular

  /// What to browse before typing: Dippy's picks, what the flock adds most, and the classics.
  enum Category: String, CaseIterable, Identifiable {
    case popular, picks, added
    var id: Self { self }
    var title: LocalizedStringKey {
      switch self {
      case .picks: "Dippy's Picks"
      case .added: "Most Added"
      case .popular: "Popular"
      }
    }
    var footer: LocalizedStringKey {
      switch self {
      case .picks: "Lesser-known stocks the flock is quietly buying or setting alerts on this week. Information, not advice."
      case .added: "What Owlfolio investors set the most new alerts on this week."
      case .popular: "The stocks and ETFs people around you watch most."
      }
    }
  }

  /// The household names everyone already knows: they belong in Popular, never in Dippy's Picks.
  private static let famous: Set<String> = [
    "AAPL", "MSFT", "NVDA", "AMZN", "GOOGL", "GOOG", "META", "TSLA", "AVGO", "BRK.B", "JPM", "LLY", "V", "MA", "UNH", "XOM",
    "NFLX", "COST", "WMT", "PG", "JNJ", "HD", "ORCL", "ABBV", "BAC", "CRM", "KO", "CVX", "AMD", "MRK", "CSCO", "PEP",
    "MCD", "ADBE", "IBM", "DIS", "INTC", "NKE", "SBUX", "BA", "F", "GM", "VOO", "SPY", "QQQ", "VT", "VTI", "IVV",
    "SAP.DE", "SIE.DE", "VWCE.DE", "EUNL.DE", "SXR8.DE", "ASML", "TSM",
  ]

  /// Dippy's picks: lesser-known stocks the flock is quietly piling into. From what Owlfolio already sees: stocks in
  /// the crowd's buy zone (and how sure the crowd is), and stocks getting a rush of new alerts this week. The famous
  /// names are left out, so this is where people discover something new. Information, not advice.
  private var picks: [SymbolMatch] {
    var score: [String: Double] = [:]
    var names: [String: String] = [:]
    var detail: [String: String] = [:]
    for item in flock.radar where !Self.famous.contains(item.symbol) {
      score[item.symbol, default: 0] += Double(item.conviction) + Double(item.watchers) / 10
      names[item.symbol] = item.name
      detail[item.symbol] = String(localized: "In the crowd's buy zone")
    }
    for item in flock.overview.trending where !Self.famous.contains(item.symbol) {
      score[item.symbol, default: 0] += Double(item.alertsThisWeek) * 2 + item.buyShare * 20
      if detail[item.symbol] == nil { detail[item.symbol] = String(localized: "\(item.alertsThisWeek) new alerts this week") }
    }
    return score.sorted { $0.value > $1.value }.prefix(8).map { symbol, _ in
      let name = names[symbol].flatMap { $0.isEmpty ? nil : $0 } ?? CompanyDirectory.name(for: symbol) ?? symbol
      return SymbolMatch(symbol: symbol, name: name, exchange: "", type: detail[symbol] ?? "")
    }
  }

  private var mostAdded: [SymbolMatch] {
    flock.overview.trending.prefix(8).map {
      SymbolMatch(symbol: $0.symbol, name: CompanyDirectory.name(for: $0.symbol) ?? $0.symbol, exchange: "",
                  type: String(localized: "\($0.alertsThisWeek) new alerts"))
    }
  }

  private var browsing: [SymbolMatch] {
    switch category {
    case .picks: picks.isEmpty ? mostAdded.filter { !Self.famous.contains($0.symbol) } : picks
    case .added: mostAdded.isEmpty ? Self.popular : mostAdded
    case .popular: Self.popular
    }
  }

  /// What people around here buy most: in Germany, Austria and Switzerland that starts with the world ETFs of their
  /// savings plans, on Xetra.
  private static var popular: [SymbolMatch] {
    let region = Locale.current.region?.identifier ?? ""
    return ["DE", "AT", "CH", "LI", "LU"].contains(region) ? european + global : global
  }

  private static let european: [SymbolMatch] = [
    SymbolMatch(symbol: "EUNL.DE", name: "iShares Core MSCI World", exchange: "Xetra", type: "ETF"),
    SymbolMatch(symbol: "VWCE.DE", name: "Vanguard FTSE All-World", exchange: "Xetra", type: "ETF"),
    SymbolMatch(symbol: "SAP.DE", name: "SAP SE", exchange: "Xetra", type: "Equity"),
  ]

  /// "Stock" in the person's language for the type names search sources use.
  fileprivate static func typeName(_ raw: String) -> String {
    switch raw.lowercased() {
    case "equity", "stock", "common stock": String(localized: "Stock")
    case "mutual fund", "mutualfund", "fund": String(localized: "Fund")
    default: raw
    }
  }

  private static let global: [SymbolMatch] = [
    SymbolMatch(symbol: "AAPL", name: "Apple Inc.", exchange: "NASDAQ", type: "Equity"),
    SymbolMatch(symbol: "NVDA", name: "NVIDIA Corporation", exchange: "NASDAQ", type: "Equity"),
    SymbolMatch(symbol: "MSFT", name: "Microsoft Corporation", exchange: "NASDAQ", type: "Equity"),
    SymbolMatch(symbol: "TSLA", name: "Tesla, Inc.", exchange: "NASDAQ", type: "Equity"),
    SymbolMatch(symbol: "AMZN", name: "Amazon.com, Inc.", exchange: "NASDAQ", type: "Equity"),
    SymbolMatch(symbol: "GOOGL", name: "Alphabet Inc.", exchange: "NASDAQ", type: "Equity"),
    SymbolMatch(symbol: "VOO", name: "Vanguard S&P 500 ETF", exchange: "NYSE Arca", type: "ETF"),
  ]

  var body: some View {
    NavigationStack(path: $path) {
      Group {
      List {
        Group {
        if query.isEmpty {
          Section {
            Picker("Browse", selection: $category.animation(.smooth)) {
              ForEach(Category.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
          }
          Section {
            ForEach(browsing) { row(for: $0) }
          } footer: {
            Text(category.footer)
          }
        } else if searchFailed {
          ContentUnavailableView("Search Unavailable", systemImage: "wifi.exclamationmark", description: Text("Check your connection and try again."))
        } else if results.isEmpty && !isSearching {
          ContentUnavailableView.search(text: query)
        } else {
          ForEach(results) { row(for: $0) }
        }
        }
        .dipwiseRows()
      }
      .dipwiseListStyle()
      .overlay {
        if isSearching && results.isEmpty { ProgressView() }
      }
      #if os(macOS)
      // In the sheet's content rather than its toolbar, where it would stay on the next step too.
      .safeAreaInset(edge: .top, spacing: 0) {
        TextField("Company or ticker", text: $query)
          .textFieldStyle(.roundedBorder)
          .controlSize(.large)
          .padding(.horizontal, 16)
          .padding(.top, 8)
          .padding(.bottom, 4)
      }
      #else
      .searchable(text: $query, placement: .dipwiseDrawer, prompt: "Company or ticker")
      #endif
      .navigationTitle("Add Stock")
      .navigationBarTitleDisplayMode(.inline)
      .dipwiseSheetClose { dismiss() }
      .navigationDestination(for: SymbolMatch.self) { match in
        StockSetupView(match: match) { symbol in
          dismiss()
          onAdded(symbol)
        }
      }
      .task(id: query) { await search() }
      .task { await flock.loadOverview() }
      }
      .dipwiseSheetBars()
    }
    .dipwiseMacSheet()
  }

  @ViewBuilder
  private func row(for match: SymbolMatch) -> some View {
    let isAdded = holdings.contains { $0.symbol == match.symbol }
    if isAdded {
      Button {
        dismiss()
        onAdded(match.symbol)
      } label: {
        SymbolRow(match: match, isAdded: true)
      }
      .buttonStyle(.plain)
    } else {
      #if os(macOS)
      // In a Mac list a navigation link only selects its row.
      Button {
        path.append(match)
      } label: {
        SymbolRow(match: match, isAdded: false)
      }
      .buttonStyle(.plain)
      #else
      NavigationLink(value: match) {
        HStack(spacing: 10) {
          SymbolRow(match: match, isAdded: false)
          DisclosureChevron()
        }
      }
      .navigationLinkIndicatorVisibility(.hidden)
      #endif
    }
  }

  private func search() async {
    let text = query.trimmingCharacters(in: .whitespaces)
    guard !text.isEmpty else {
      results = []
      return
    }
    try? await Task.sleep(for: .milliseconds(300))
    guard !Task.isCancelled else { return }
    isSearching = true
    defer { isSearching = false }
    do {
      results = try await QuoteService().search(text)
      searchFailed = false
    } catch {
      if !Task.isCancelled { searchFailed = true }
    }
  }
}

private struct SymbolRow: View {
  var match: SymbolMatch
  var isAdded: Bool

  var body: some View {
    HStack(spacing: 12) {
      TickerBadge(symbol: match.symbol, size: 38)
      VStack(alignment: .leading, spacing: 2) {
        Text(match.symbol)
          .font(.headline)
        Text(match.name)
          .font(.subheadline)
          .foregroundStyle(Palette.secondaryText)
          .lineLimit(1)
      }
      Spacer()
      if isAdded {
        Text("Added")
          .font(.caption.bold())
          .foregroundStyle(Palette.secondaryText)
      } else {
        Text([AddStockView.typeName(match.type), match.exchange].filter { !$0.isEmpty }.joined(separator: " · "))
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
      }
    }
    .contentShape(.rect)
  }
}
