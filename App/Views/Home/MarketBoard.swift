import SwiftUI

/// "Today's Market" on Home: the day's biggest winners and losers, and what Dipwise investors add
/// most. One card, one switch, five rows, the way Apple's Stocks keeps a list calm.
struct MarketBoard: View {
  var heldSymbols: Set<String>
  var exploreFlock: () -> Void

  @Environment(FlockService.self) private var flock
  @AppStorage("home.marketBoard") private var board = Board.winners
  private var movers = MarketMovers.shared

  init(heldSymbols: Set<String>, exploreFlock: @escaping () -> Void) {
    self.heldSymbols = heldSymbols
    self.exploreFlock = exploreFlock
  }

  enum Board: String, CaseIterable, Identifiable {
    case winners, losers, added
    var id: Self { self }

    var title: LocalizedStringKey {
      switch self {
      case .winners: "Winners"
      case .losers: "Losers"
      case .added: "Most Added"
      }
    }
  }

  private struct Row: Identifiable {
    var symbol: String
    var detail: String
    var value: String
    var price: String?
    var color: Color
    var id: String { symbol }
  }

  private var available: [Board] {
    var boards: [Board] = []
    if !movers.quotes.isEmpty { boards += [.winners, .losers] }
    if !flock.flows.isEmpty { boards.append(.added) }
    return boards
  }

  private var shown: Board { available.contains(board) ? board : (available.first ?? .winners) }

  private var rows: [Row] {
    let signed = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(1)).sign(strategy: .always())
    switch shown {
    case .winners, .losers:
      return (shown == .winners ? movers.winners : movers.losers).map { quote in
        Row(symbol: quote.symbol, detail: quote.name.companyShortName, value: quote.change.formatted(signed),
            price: quote.formatted(quote.price), color: quote.change >= 0 ? Palette.gain : Palette.loss)
      }
    case .added:
      return flock.flows.filter { $0.buyers > 0 }.sorted { $0.buyers > $1.buyers }.prefix(5).map { flow in
        Row(symbol: flow.symbol, detail: String(localized: "\(flow.buyShare.formatted(.percent.precision(.fractionLength(0)))) buying"),
            value: String(localized: "\(flow.buyers) added"), color: Palette.buy)
      }
    }
  }

  private var subtitle: LocalizedStringKey {
    switch shown {
    case .winners, .losers: "Popular stocks, by today's move"
    case .added: "Added to portfolios by Owlfolio investors this week"
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Today's Market", subtitle: subtitle) { EmptyView() }
      if available.count > 1 {
        Picker("List", selection: Binding(get: { shown }, set: { board = $0 })) {
          ForEach(available) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
      }
      VStack(spacing: 0) {
        if rows.isEmpty {
          Text(shown == .losers ? "Nothing is down today." : "Nothing is up today.")
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
          // Every row opens the stock's own page, watched or not.
          NavigationLink(value: StockRoute(symbol: row.symbol)) { rowView(row, rank: index + 1) }
            .buttonStyle(.plain)
          if index < rows.count - 1 {
            Divider().padding(.leading, 98)
          }
        }
      }
      .cardStyle()
      .animation(.smooth, value: shown)
    }
    .sensoryFeedback(.selection, trigger: board)
    .task(id: flock.overview.trending.count) {
      if flock.overview.trending.isEmpty { await flock.loadOverview() }
      let crowd = flock.overview.trending.map(\.symbol) + flock.flows.map(\.symbol)
      await movers.load(adding: crowd)
    }
    .opacity(available.isEmpty ? 0 : 1)
    .frame(height: available.isEmpty ? 0 : nil)
    .accessibilityHidden(available.isEmpty)
  }

  private func rowView(_ row: Row, rank: Int) -> some View {
    HStack(spacing: 12) {
      Text("\(rank)")
        .font(.subheadline.weight(.semibold).monospacedDigit())
        .foregroundStyle(Palette.secondaryText)
        .lineLimit(1)
        .fixedSize()
        .frame(minWidth: 22, alignment: .center)
      TickerBadge(symbol: row.symbol, size: 40)
      VStack(alignment: .leading, spacing: 2) {
        Text(row.symbol)
          .font(.headline)
          .fixedSize()
        Text(row.detail)
          .font(.subheadline)
          .foregroundStyle(Palette.secondaryText)
          .lineLimit(1)
      }
      Spacer(minLength: 8)
      // The same as the Dip Scanner's rows: the number that matters in its color, the price quietly under it.
      VStack(alignment: .trailing, spacing: 2) {
        Text(row.value)
          .font(.headline.monospacedDigit())
          .foregroundStyle(row.color)
          .lineLimit(1)
          .fixedSize()
        if let price = row.price {
          Text(price)
            .font(.caption.monospacedDigit())
            .foregroundStyle(Palette.secondaryText)
            .lineLimit(1)
            .fixedSize()
        }
      }
      // The numbers keep their full width; a long company name is what gets shortened.
      .layoutPriority(1)
      DisclosureChevron()
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .contentShape(.rect)
    .accessibilityElement(children: .combine)
    .accessibilityInputLabels([row.symbol])
  }
}
