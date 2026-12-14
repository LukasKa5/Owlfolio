import SwiftData
import SwiftUI

/// Every stock the user follows, with price, trend, and how close it is to their plan.
struct WatchlistView: View {
  private enum Sort: String, CaseIterable, Identifiable {
    case added = "Date added"
    case symbol = "Name"
    case change = "Today's move"
    case value = "Position value"
    case closest = "Closest to a plan"
    var id: Self { self }
  }

  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @Environment(FlockService.self) private var flock
  @Environment(\.modelContext) private var modelContext
  @AppStorage("watchlistSort") private var sortRaw = Sort.added.rawValue
  @State private var showsAddStock = false
  @State private var path = NavigationPath()
  @State private var search = ""

  private var sort: Sort { Sort(rawValue: sortRaw) ?? .added }

  /// Only stocks added to the watchlist: alerts and positions alone keep a stock in Alerts and Portfolio, not here.
  private var watched: [Holding] { holdings.filter(\.isWatched) }

  private var sorted: [Holding] {
    let holdings = watched
    let filtered = search.isEmpty ? holdings : holdings.filter {
      $0.symbol.localizedCaseInsensitiveContains(search) || $0.name.localizedCaseInsensitiveContains(search)
    }
    switch sort {
    case .added: return filtered
    case .symbol: return filtered.sorted { $0.symbol < $1.symbol }
    case .change: return filtered.sorted { (quotes[$0.symbol]?.change ?? 0) > (quotes[$1.symbol]?.change ?? 0) }
    case .value: return filtered.sorted { value(of: $0) > value(of: $1) }
    case .closest: return filtered.sorted { nearestDistance($0) < nearestDistance($1) }
    }
  }

  private func value(of holding: Holding) -> Double {
    quotes[holding.symbol].flatMap { quotes.toBase(holding.value(at: $0.price), from: $0.currency) } ?? 0
  }

  private func nearestDistance(_ holding: Holding) -> Double {
    guard let quote = quotes[holding.symbol] else { return .infinity }
    return holding.activeAlerts.compactMap { $0.distance(for: quote) }.min() ?? .infinity
  }

  var body: some View {
    NavigationStack(path: $path) {
      content
      .navigationTitle("Watchlist")
      .task(id: holdings.map(\.symbol)) { await quotes.keepIntradayFresh(symbols: holdings.map(\.symbol)) }
      .searchable(text: $search, prompt: "Search your stocks")
      .refreshable { await quotes.refresh(symbols: holdings.map(\.symbol)) }
      .toolbar {
        ToolbarItem(placement: .dipwiseLeading) {
          Menu("Sort", systemImage: "arrow.up.arrow.down") {
            Picker("Sort by", selection: $sortRaw.animation(.smooth)) {
              ForEach(Sort.allCases) { Text($0.rawValue).tag($0.rawValue) }
            }
          }
        }
        ToolbarItem(placement: .dipwiseTrailing) {
          Button("Add Stock", systemImage: "plus") { showsAddStock = true }
        }
      }
      .overlay {
        if holdings.isEmpty {
          ContentUnavailableView {
            Label("Your watchlist is empty", systemImage: "binoculars")
          } description: {
            Text("Add the stocks you own or want to buy. Dippy keeps an eye on them.")
          } actions: {
            Button("Add Stock") { showsAddStock = true }
              .buttonStyle(.dipwisePrimary)
          }
        }
      }
      #if DEBUG
      // Development only: `-startTab watchlist -openStock NVDA` opens that stock from the Watchlist.
      .task { if Router.shared.selectedTab == .watchlist, let symbol = Router.startStock, path.isEmpty { path.append(symbol) } }
      #endif
      .dipwiseHomeScreens()
      .dipwiseSheet(isPresented: $showsAddStock) {
        AddStockView { symbol in path = NavigationPath([symbol]) }
      }
    }
  }

  @ViewBuilder
  private var content: some View {
    #if os(macOS)
    // Cards on the same canvas as every other screen. A Mac list would draw its own bands and lines.
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        if !holdings.isEmpty { summary }
        if !sorted.isEmpty {
          VStack(spacing: 0) {
            ForEach(sorted) { holding in
              Button {
                // Always one stock deep: a fresh path, so the back button returns to the list and never walks back
                // through stocks opened earlier (a quick double click used to push the same stock twice, too).
                path = NavigationPath([holding.symbol])
              } label: {
                WatchlistRow(holding: holding, quote: quotes[holding.symbol], today: quotes.intraday[holding.symbol]?.values)
                  .padding(.horizontal, 16)
                  .padding(.vertical, 12)
                  .contentShape(.rect)
                  .modifier(RowHover())
              }
              .buttonStyle(.plain)
              .contextMenu {
                Button("Remove from Watchlist", systemImage: "trash", role: .destructive) { remove([holding]) }
              }
              .accessibilityAction(named: "Remove from Watchlist") { remove([holding]) }
              .accessibilityInputLabels([holding.symbol])
              if holding.id != sorted.last?.id {
                Divider().padding(.leading, 72)
              }
            }
          }
          .cardStyle()
        }
      }
      .padding(.horizontal, 20)
      .padding(.top, 8)
      .padding(.bottom, 32)
      .frame(maxWidth: 900)
      .frame(maxWidth: .infinity)
      .dipwiseNoSideScroll()
    }
    .background(Palette.canvas)
    #else
    List {
      if !holdings.isEmpty {
        Section {
          summary
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
        }
      }
      Section {
        ForEach(sorted) { holding in
          NavigationLink(value: holding.symbol) {
            HStack(spacing: 10) {
              WatchlistRow(holding: holding, quote: quotes[holding.symbol], today: quotes.intraday[holding.symbol]?.values)
              DisclosureChevron()
            }
          }
          .listRowBackground(Palette.card)
        }
        .onDelete { offsets in remove(offsets.map { sorted[$0] }) }
      }
    }
    .dipwiseGroupedList()
    .navigationLinkIndicatorVisibility(.hidden)
    .scrollContentBackground(.hidden)
    .background(Palette.canvas)
    #endif
  }

  private func remove(_ items: [Holding]) {
    for holding in items {
      for alert in holding.alerts ?? [] {
        Task { await flock.withdraw(alert) }
      }
      modelContext.delete(holding)
    }
    try? modelContext.save()
    SnapshotPublisher.publish(context: modelContext)
  }

  private var summary: some View {
    let changes = holdings.compactMap { quotes[$0.symbol]?.change }
    let up = changes.filter { $0 > 0 }.count
    return HStack(spacing: 12) {
      SummaryPill(value: "\(holdings.count)", label: holdings.count == 1 ? "stock" : "stocks", color: .primary)
      SummaryPill(value: "\(up)", label: "up today", color: Palette.gain)
      SummaryPill(value: "\(changes.count - up)", label: "down today", color: Palette.loss)
    }
  }
}

private struct SummaryPill: View {
  var value: String
  var label: LocalizedStringKey
  var color: Color

  var body: some View {
    VStack(spacing: 2) {
      Text(value)
        .font(.title3.bold().monospacedDigit())
        .foregroundStyle(color)
      Text(label)
        .font(.caption.weight(.semibold))
        .foregroundStyle(Palette.secondaryText)
    }
    .lineLimit(2)
    .multilineTextAlignment(.center)
    .dipwiseScale(0.8)
    .frame(maxWidth: .infinity)
    .padding(.vertical, 12)
    .padding(.horizontal, 6)
    .background(Palette.card, in: .rect(cornerRadius: 18))
    .accessibilityElement(children: .combine)
  }
}

private struct WatchlistRow: View {
  var holding: Holding
  var quote: Quote?
  /// Today's line (or the last session's, while the market is shut), to match the change beside it.
  var today: [Double]? = nil
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      // At the largest text sizes the price moves under the name, so neither gets cut off.
      let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
      layout {
        HStack(spacing: 12) {
          TickerBadge(symbol: holding.symbol, size: 44)
          VStack(alignment: .leading, spacing: 2) {
            Text(holding.symbol)
              .font(.headline)
              .lineLimit(1)
            Text(holding.isOwned ? "\(holding.shares.formatted()) shares" : holding.name.companyShortName)
              .font(.subheadline)
              .foregroundStyle(Palette.secondaryText)
              .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
          }
        }
        // "120 shares" reads in full before the sparkline gets its room; the line narrows instead.
        .layoutPriority(1)
        Spacer(minLength: 4)
        if let quote {
          // Long names truncate before anything else, so the price never wraps.
          if !dynamicTypeSize.isAccessibilitySize {
            Sparkline(values: (today?.count ?? 0) > 1 ? today! : Array(quote.closes.suffix(22)))
              .frame(minWidth: 32, maxWidth: 56)
              .frame(height: 30)
          }
          VStack(alignment: .trailing, spacing: 4) {
            Text(quote.formatted(quote.price))
              .font(.headline.monospacedDigit())
              .lineLimit(1)
              .dipwiseScale(0.5)
              .contentTransition(.numericText(value: quote.price))
            // As everywhere else in the app: the move in its color, no pill.
            Text(quote.change, format: .percent.precision(.fractionLength(2)).sign(strategy: .always()))
              .contentTransition(.numericText(value: quote.change))
              .font(.subheadline.weight(.semibold).monospacedDigit())
              .lineLimit(1)
              .dipwiseScale(0.5)
              .foregroundStyle(quote.change >= 0 ? Palette.gain : Palette.loss)
          }
          .fixedSize()
          .layoutPriority(2)
        } else {
          ProgressView()
        }
      }
    }
    .padding(.vertical, 6)
    .accessibilityElement(children: .combine)
  }
}

#if os(macOS)
/// A Mac list row that lights up under the pointer.
private struct RowHover: ViewModifier {
  @State private var isHovered = false

  func body(content: Content) -> some View {
    content
      .background(Palette.buy.opacity(isHovered ? 0.08 : 0))
      .onHover { hovering in withAnimation(.snappy(duration: 0.18)) { isHovered = hovering } }
  }
}
#endif
