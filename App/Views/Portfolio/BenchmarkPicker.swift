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

/// A menu of popular benchmarks, plus a search for any stock or ETF. The search sheet is presented by the screen
/// (`BenchmarkSearchSheet`), not from here: the menu sits on a navy card that's always dark, and a sheet opened from
/// inside it would be dark too, unlike every other sheet in light mode.
struct BenchmarkMenu: View {
  @Binding var showsSearch: Bool
  @AppStorage(BenchmarkChoice.symbolKey) private var symbol = Benchmark.symbol
  @AppStorage(BenchmarkChoice.nameKey) private var name = "S&P 500 (SPY)"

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
  }

  private func choose(_ newSymbol: String) {
    guard let choice = BenchmarkChoice.presets.first(where: { $0.symbol == newSymbol }) else { return }
    symbol = choice.symbol
    name = choice.name
  }
}

/// The "Any Stock or ETF…" sheet, saving the choice as the benchmark.
struct BenchmarkSearchSheet: View {
  @AppStorage(BenchmarkChoice.symbolKey) private var symbol = Benchmark.symbol
  @AppStorage(BenchmarkChoice.nameKey) private var name = "S&P 500 (SPY)"

  var body: some View {
    BenchmarkSearch { match in
      symbol = match.symbol
      name = match.name
    }
  }
}

/// Choosing what to compare with, laid out like Add Stock: popular benchmarks first, and a search for any stock or ETF.
/// The current choice has a checkmark.
private struct BenchmarkSearch: View {
  var choose: (SymbolMatch) -> Void
  @Environment(\.dismiss) private var dismiss
  @AppStorage(BenchmarkChoice.symbolKey) private var current = Benchmark.symbol
  @State private var query = ""
  @State private var results: [SymbolMatch] = []
  @State private var isSearching = false
  @State private var searchFailed = false

  var body: some View {
    NavigationStack {
      Group {
        List {
          Group {
            if query.isEmpty {
              Section {
                ForEach(BenchmarkChoice.presets) { preset in
                  row(SymbolMatch(symbol: preset.symbol, name: preset.name, exchange: "", type: ""))
                }
              } header: {
                Text("Popular benchmarks")
              } footer: {
                Text("Indexes are followed through the ETFs that track them.")
              }
            } else if searchFailed {
              ContentUnavailableView("Search Unavailable", systemImage: "wifi.exclamationmark", description: Text("Check your connection and try again."))
            } else if results.isEmpty && !isSearching {
              ContentUnavailableView.search(text: query)
            } else {
              ForEach(results) { row($0) }
            }
          }
          .dipwiseRows()
        }
        .dipwiseListStyle()
        .overlay {
          if isSearching && results.isEmpty { ProgressView() }
        }
        #if os(macOS)
        .safeAreaInset(edge: .top, spacing: 0) {
          TextField("ETF or stock", text: $query)
            .textFieldStyle(.roundedBorder)
            .controlSize(.large)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 4)
        }
        #else
        .searchable(text: $query, placement: .dipwiseDrawer, prompt: "ETF or stock")
        #endif
        .task(id: query) { await search() }
        .navigationTitle("Compare With")
        .navigationBarTitleDisplayMode(.inline)
        .dipwiseSheetClose { dismiss() }
      }
      .dipwiseSheetBars()
    }
    .dipwiseMacSheet()
  }

  private func row(_ match: SymbolMatch) -> some View {
    Button {
      choose(match)
      dismiss()
    } label: {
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
        Spacer(minLength: 8)
        if match.symbol == current {
          Image(systemName: "checkmark")
            .font(.body.weight(.semibold))
            .foregroundStyle(.tint)
            .accessibilityLabel("Selected")
        } else if !match.exchange.isEmpty {
          Text(match.exchange)
            .font(.caption)
            .foregroundStyle(Palette.secondaryText)
        }
      }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(match.symbol == current ? .isSelected : [])
  }

  private func search() async {
    let text = query.trimmingCharacters(in: .whitespaces)
    guard !text.isEmpty else {
      results = []
      searchFailed = false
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
      guard !Task.isCancelled else { return }
      results = []
      searchFailed = true
    }
  }
}
