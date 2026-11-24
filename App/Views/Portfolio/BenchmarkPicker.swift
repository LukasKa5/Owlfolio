import SwiftUI

/// What the portfolio is compared with: any ETF or stock, chosen by the user. Indexes are followed through ETFs.
struct BenchmarkChoice: Hashable, Identifiable {
  var symbol: String
  var name: String
  var id: String { symbol }

  static let presets: [BenchmarkChoice] = [
    BenchmarkChoice(symbol: "SPY", name: "S&P 500 (SPY)"),
    BenchmarkChoice(symbol: "QQQ", name: "Nasdaq 100 (QQQ)"),
    BenchmarkChoice(symbol: "VTI", name: "Total US Market (VTI)"),
    BenchmarkChoice(symbol: "VT", name: "Total World (VT)"),
    BenchmarkChoice(symbol: "VWCE.DE", name: "FTSE All-World (VWCE)"),
    BenchmarkChoice(symbol: "SCHD", name: "US Dividend (SCHD)"),
    BenchmarkChoice(symbol: "VGK", name: "Europe (VGK)"),
  ]

  static let symbolKey = "benchmark.symbol"
  static let nameKey = "benchmark.name"

  /// Older versions could compare with an index level or with crypto, which the data plan doesn't carry: indexes move
  /// to the ETF that tracks them, anything else back to the S&P 500.
  static func migrateToSupportedSymbol() {
    let defaults = UserDefaults.standard
    guard let saved = defaults.string(forKey: symbolKey) else { return }
    let tracked = MarketData.trackingETF(for: saved)
    guard tracked != saved || !MarketData.isSupported(saved) else { return }
    let choice = presets.first { $0.symbol == tracked } ?? presets[0]
    defaults.set(choice.symbol, forKey: symbolKey)
    defaults.set(choice.name, forKey: nameKey)
  }
}

/// A menu of popular benchmarks, plus a search for any stock or ETF.
struct BenchmarkMenu: View {
  @AppStorage(BenchmarkChoice.symbolKey) private var symbol = Benchmark.symbol
  @AppStorage(BenchmarkChoice.nameKey) private var name = "S&P 500 (SPY)"
  @State private var showsSearch = false

  var body: some View {
    Menu {
      Picker("Compare with", selection: Binding(get: { symbol }, set: { choose($0) })) {
        ForEach(BenchmarkChoice.presets) { Text($0.name).tag($0.symbol) }
        if !BenchmarkChoice.presets.contains(where: { $0.symbol == symbol }) {
          Text(name).tag(symbol)
        }
      }
      Button("Any Stock or ETF…", systemImage: "magnifyingglass") { showsSearch = true }
    } label: {
      HStack(spacing: 4) {
        Text("vs \(name)")
          .lineLimit(1)
          .dipwiseScale(0.7)
        Image(systemName: "chevron.up.chevron.down")
          .font(.caption2.weight(.bold))
      }
      .font(.subheadline.weight(.semibold))
    }
    .dipwiseSheet(isPresented: $showsSearch) {
      BenchmarkSearch { match in
        symbol = match.symbol
        name = match.name
      }
    }
  }

  private func choose(_ newSymbol: String) {
    guard let choice = BenchmarkChoice.presets.first(where: { $0.symbol == newSymbol }) else { return }
    symbol = choice.symbol
    name = choice.name
  }
}

/// Search for any symbol to compare with.
private struct BenchmarkSearch: View {
  var choose: (SymbolMatch) -> Void
  @Environment(\.dismiss) private var dismiss
  @State private var query = ""
  @State private var results: [SymbolMatch] = []

  var body: some View {
    NavigationStack {
      Group {
      List(results) { match in
        Button {
          choose(match)
          dismiss()
        } label: {
          HStack(spacing: 12) {
            TickerBadge(symbol: match.symbol, size: 34)
            VStack(alignment: .leading, spacing: 2) {
              Text(match.symbol).font(.headline)
              Text(match.name)
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
                .lineLimit(1)
            }
          }
        }
        .buttonStyle(.plain)
      }
      .overlay {
        if results.isEmpty {
          ContentUnavailableView("Compare With Anything", systemImage: "chart.line.uptrend.xyaxis",
                                 description: Text("Search for an ETF or a stock."))
        }
      }
      .searchable(text: $query, placement: .dipwiseDrawer, prompt: "ETF or stock")
      .task(id: query) {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { results = []; return }
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled else { return }
        results = (try? await QuoteService().search(text)) ?? []
      }
      .navigationTitle("Compare With")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .close) { dismiss() }
        }
      }
      }
      .dipwiseSheetBars()
    }
  }
}
