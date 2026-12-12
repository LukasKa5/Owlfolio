import SwiftData
import SwiftUI

/// The Dip Scanner: the popular stocks and ETFs that got cheaper, three ways (furthest below their high, near their
/// low for the year, oversold), each one tap from its page and its buy zone. From High is free; the other two show
/// their top two free and the rest with Pro, as Live signals. (Today's drops are Today's Market's, on Home.)
struct DipScannerView: View {
  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(SubscriptionManager.self) private var subscription
  @AppStorage("dipScanner.filter.v2") private var filter = DipScanner.Filter.fromHigh
  private var movers = MarketMovers.shared

  private var dips: [DipScanner.Dip] { DipScanner.dips(in: movers.quotes, filter: filter) }
  private static let freeRows = 2

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        Picker("Show", selection: $filter.animation(.smooth)) {
          ForEach(DipScanner.Filter.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        Text(filter.subtitle)
          .font(.subheadline)
          .foregroundStyle(Palette.secondaryText)
        if movers.quotes.isEmpty {
          ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
        } else if dips.isEmpty {
          EmptyHint(systemImage: "checkmark.circle", text: "No dips here right now. A calm market is a fine market.")
        } else {
          VStack(spacing: 0) {
            ForEach(Array(dips.enumerated()), id: \.element.id) { index, dip in
              DipRow(dip: dip, filter: filter, rank: index + 1, isHeld: holdings.contains { $0.symbol == dip.quote.symbol })
                .proLocked(filter != .fromHigh && !subscription.isPro && index >= Self.freeRows,
                           message: "See every dip the scanner finds", feature: .scanner, prompt: index == Self.freeRows)
              if index < dips.count - 1 { Divider().padding(.leading, 98) }
            }
          }
          .cardStyle()
        }
        Text("From the most-followed stocks and ETFs, and yours. Not investment advice.")
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
      }
      .padding(20)
      .dipwiseReadableColumn()
      .frame(maxWidth: .infinity)
    }
    .background(Palette.canvas)
    .navigationTitle("Dip Scanner")
    .navigationBarTitleDisplayMode(.inline)
    .sensoryFeedback(.selection, trigger: filter)
    .task { await movers.load(adding: holdings.map(\.symbol)) }
    .refreshable { await movers.load(adding: holdings.map(\.symbol)) }
  }
}

/// One dip, laid out like a row of Today's Market: rank, logo, ticker and name, and the reason it's on the list.
struct DipRow: View {
  @Environment(QuoteStore.self) private var quotes
  var dip: DipScanner.Dip
  var filter: DipScanner.Filter
  var rank: Int
  var isHeld: Bool

  var body: some View {
    // Always the stock's own page; it's added to the watchlist only if the user asks there.
    NavigationLink(value: StockRoute(symbol: dip.quote.symbol)) { content }
      .buttonStyle(.plain)
      .simultaneousGesture(TapGesture().onEnded { quotes.store(dip.quote) })
  }

  private var content: some View {
    HStack(spacing: 12) {
      Text("\(rank)")
        .font(.subheadline.weight(.semibold).monospacedDigit())
        .foregroundStyle(Palette.secondaryText)
        .lineLimit(1)
        .fixedSize()
        .frame(minWidth: 22, alignment: .center)
      TickerBadge(symbol: dip.quote.symbol, size: 40)
      VStack(alignment: .leading, spacing: 2) {
        Text(dip.quote.symbol)
          .font(.headline)
        Text(dip.quote.name.companyShortName)
          .font(.subheadline)
          .foregroundStyle(Palette.secondaryText)
          .lineLimit(1)
      }
      Spacer(minLength: 8)
      VStack(alignment: .trailing, spacing: 2) {
        Text(dip.label(for: filter))
          .font(.headline.monospacedDigit())
          .foregroundStyle(filter == .oversold ? Palette.amberText : Palette.loss)
          .lineLimit(1)
          .fixedSize()
        Text(dip.quote.formatted(dip.quote.price))
          .font(.caption.monospacedDigit())
          .foregroundStyle(Palette.secondaryText)
          .lineLimit(1)
          .fixedSize()
      }
      DisclosureChevron()
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .contentShape(.rect)
  }
}

/// Home's Dip Scanner card: today's three biggest drops among popular stocks, and the way to the whole scanner.
struct DipScannerCard: View {
  var heldSymbols: Set<String>
  private var movers = MarketMovers.shared

  init(heldSymbols: Set<String>) {
    self.heldSymbols = heldSymbols
  }

  private var dips: [DipScanner.Dip] { Array(DipScanner.dips(in: movers.quotes, filter: .fromHigh).prefix(3)) }

  var body: some View {
    if !movers.quotes.isEmpty {
      VStack(alignment: .leading, spacing: 14) {
        SectionHeader(title: "Dip Scanner", subtitle: "Popular stocks furthest below their high") {
          NavigationLink("See All", value: HomeScreen.dipScanner)
            .font(.subheadline.weight(.semibold))
        }
        VStack(spacing: 0) {
          if dips.isEmpty {
            Text("Nothing popular is 10% below its high right now.")
              .font(.subheadline)
              .foregroundStyle(Palette.secondaryText)
              .frame(maxWidth: .infinity, alignment: .leading)
              .padding(16)
          }
          ForEach(Array(dips.enumerated()), id: \.element.id) { index, dip in
            DipRow(dip: dip, filter: .fromHigh, rank: index + 1, isHeld: heldSymbols.contains(dip.quote.symbol))
            if index < dips.count - 1 { Divider().padding(.leading, 98) }
          }
        }
        .cardStyle()
      }
    }
  }
}
