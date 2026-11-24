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
          Section("Popular") {
            ForEach(Self.popular) { row(for: $0) }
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
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .close) { dismiss() }
        }
      }
      .navigationDestination(for: SymbolMatch.self) { match in
        StockSetupView(match: match) { symbol in
          dismiss()
          onAdded(symbol)
        }
      }
      .task(id: query) { await search() }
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
