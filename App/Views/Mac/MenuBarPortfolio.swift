#if os(macOS)
import SwiftData
import SwiftUI

/// Your portfolio in the Mac's menu bar, always one glance away: today's change up top, and the numbers, your closest
/// plans, and your biggest movers one click down.
struct MenuBarLabel: View {
  @Query private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @AppStorage(MenuBarSetting.showsValueKey) private var showsValue = false
  @Environment(\.openWindow) private var openWindow
  @Environment(\.modelContext) private var modelContext
  @Environment(FlockService.self) private var flock

  var body: some View {
    label
      // Keeps the numbers and alerts current with the window closed. Prices are delayed, so every few minutes is enough.
      .task {
        while !Task.isCancelled {
          await MarketMonitor.refresh(context: modelContext, quotes: quotes, flock: flock)
          try? await Task.sleep(for: .seconds(300))
        }
      }
      // The label is alive from launch, so it can make sure the app never starts with no window at all.
      .task {
        guard !MenuBarSetting.didCheckWindow else { return }
        MenuBarSetting.didCheckWindow = true
        try? await Task.sleep(for: .seconds(1))
        if !NSApp.windows.contains(where: { !($0.className.contains("StatusBar")) && $0.isVisible && $0.frame.width > 400 }) {
          openWindow(id: "main")
          NSApp.activate()
        }
      }
  }

  @ViewBuilder private var label: some View {
    let summary = PortfolioSummary(holdings: holdings, quotes: quotes.quotes, baseCurrency: quotes.baseCurrency, convert: quotes.toBase)
    if summary.hasPositions {
      let change = summary.dayChange.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always()))
      Label(showsValue ? "\(quotes.formatBase(summary.totalValue)) \(change)" : change,
            systemImage: summary.dayChange >= 0 ? "arrow.up.right" : "arrow.down.right")
        .labelStyle(.titleAndIcon)
    } else {
      Label("Dipwise", systemImage: "chart.line.uptrend.xyaxis")
    }
  }
}

enum MenuBarSetting {
  static let showsValueKey = "menuBar.showsValue"
  @MainActor static var didCheckWindow = false
}

struct MenuBarPortfolio: View {
  @Query private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @Environment(\.openWindow) private var openWindow
  @Environment(\.dismiss) private var dismiss
  @Environment(\.modelContext) private var modelContext
  @Environment(FlockService.self) private var flock
  @AppStorage(MenuBarSetting.showsValueKey) private var showsValue = false
  @AppStorage("menuBar.section") private var section = MenuBarSection.movers
  @Namespace private var tabs

  var body: some View {
    let summary = PortfolioSummary(holdings: holdings, quotes: quotes.quotes, baseCurrency: quotes.baseCurrency, convert: quotes.toBase)
    VStack(alignment: .leading, spacing: 16) {
      header(summary)
      if !holdings.isEmpty {
        sectionPicker
        rows(summary)
      }
      Rectangle()
        .fill(.white.opacity(0.12))
        .frame(height: 1)
      Toggle("Show value in the menu bar", isOn: $showsValue)
        .font(.subheadline)
        .tint(Palette.buy)
      HStack {
        Button("Open Dipwise", action: openMain)
          .buttonStyle(.dipwisePrimary)
        Spacer()
        Button("Quit") { NSApp.terminate(nil) }
          .buttonStyle(.plain)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(Palette.secondaryText)
          .frame(minHeight: 44)
      }
    }
    .padding(18)
    .frame(width: 320)
    // The same navy as the icon, the hero cards and the Live Activity.
    .background(Brand.nightMiddle)
    .environment(\.colorScheme, .dark)
    .task {
      await MarketMonitor.refresh(context: modelContext, quotes: quotes, flock: flock)
      await EarningsStore.shared.load(symbols: holdings.map(\.symbol))
    }
  }

  private func header(_ summary: PortfolioSummary) -> some View {
    HStack(alignment: .top) {
      if summary.hasPositions {
        VStack(alignment: .leading, spacing: 2) {
          Text("Portfolio")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Palette.secondaryText)
          Text(quotes.formatBase(summary.totalValue))
            .font(.system(.title, design: .rounded, weight: .bold).monospacedDigit())
            .lineLimit(1)
            .minimumScaleFactor(0.7)
          Text("\(summary.dayChange.formatted(.percent.precision(.fractionLength(2)).sign(strategy: .always()))) today")
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundStyle(summary.dayChange >= 0 ? Palette.buy : Palette.sell)
        }
      } else {
        Text("Add a stock in Dipwise, and it shows up here.")
          .font(.subheadline)
          .foregroundStyle(Palette.secondaryText)
      }
      Spacer(minLength: 8)
      LivelyOwl(mood: OwlMood.current(dayChange: summary.dayChange, isAwake: OwlWake.shared.isAwake))
        .frame(width: 54, height: 62)
        .accessibilityLabel("Dippy")
    }
  }

  /// The same sliding pill as the period picker on the portfolio card, so the two read as one control.
  private var sectionPicker: some View {
    HStack(spacing: 0) {
      ForEach(MenuBarSection.allCases) { item in
        Button {
          withAnimation(.snappy) { section = item }
        } label: {
          Text(item.title)
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(section == item ? AnyShapeStyle(.white) : AnyShapeStyle(Palette.secondaryText))
            .frame(maxWidth: .infinity, minHeight: 36)
            .background {
              if section == item {
                Capsule().fill(.white.opacity(0.18)).matchedGeometryEffect(id: "selection", in: tabs)
              }
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(section == item ? .isSelected : [])
      }
    }
    .padding(3)
    .background(.white.opacity(0.08), in: .capsule)
  }

  // MARK: Lists

  @ViewBuilder
  private func rows(_ summary: PortfolioSummary) -> some View {
    VStack(spacing: 2) {
      switch section {
      case .movers:
        let movers = summary.positions.sorted { abs($0.quote.change) > abs($1.quote.change) }.prefix(5)
        if movers.isEmpty { hint("Stocks you own show up here.") }
        ForEach(Array(movers)) { position in
          row(position.holding.symbol, position.quote.formatted(position.quote.price),
              position.quote.change.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())),
              position.quote.change >= 0 ? Palette.buy : Palette.sell)
        }
      case .plans:
        let plans = Array(summary.nearestAlerts.prefix(5))
        if plans.isEmpty { hint("Open a stock and add alerts. Dippy will watch them for you.") }
        ForEach(plans) { alert in
          if let quote = quotes[alert.symbol], let distance = alert.distance(for: quote) {
            row(alert.symbol, alert.kind.title, distance == 0 ? String(localized: "Now") : distance.formatted(.percent.precision(.fractionLength(1))),
                alert.kind.side.color)
          }
        }
      case .earnings:
        let outlook = EarningsOutlook.make(positions: holdings.compactMap { holding in
          quotes[holding.symbol].map { (symbol: holding.symbol, value: quotes.toBase(holding.value(at: $0.price), from: $0.currency) ?? 0, weight: 0, quote: $0) }
        }, histories: EarningsStore.shared.histories, days: 45)
        if outlook.items.isEmpty { hint("No earnings coming up for your stocks.") }
        ForEach(outlook.items.prefix(5), id: \.symbol) { item in
          row(item.symbol, item.report.estimate.map { String(localized: "Expected \($0.formatted(.currency(code: quotes[item.symbol]?.currency ?? "USD")))") } ?? "",
              item.report.date.formatted(.dateTime.month(.abbreviated).day()), .primary)
        }
      }
    }
    .frame(minHeight: 170, alignment: .top)
  }

  private func hint(_ text: LocalizedStringKey) -> some View {
    Text(text)
      .font(.subheadline)
      .foregroundStyle(Palette.secondaryText)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.vertical, 6)
  }

  private func row(_ symbol: String, _ detail: String, _ value: String, _ color: Color) -> some View {
    Button {
      Router.shared.open(symbol: symbol)
      openMain()
    } label: {
      MenuBarRow(symbol: symbol, detail: detail, value: value, color: color)
    }
    .buttonStyle(.plain)
    .accessibilityHint("Opens this stock")
  }

  private func openMain() {
    NSApp.activate()
    openWindow(id: "main")
    dismiss()
  }
}

enum MenuBarSection: String, CaseIterable, Identifiable {
  case movers, plans, earnings

  var id: Self { self }
  var title: LocalizedStringKey {
    switch self {
    case .movers: "Movers"
    case .plans: "Plans"
    case .earnings: "Earnings"
    }
  }
}

/// One stock in the panel, lighting up under the pointer so it's clear it opens.
private struct MenuBarRow: View {
  var symbol: String
  var detail: String
  var value: String
  var color: Color
  @State private var isHovered = false

  var body: some View {
    HStack(spacing: 10) {
      TickerBadge(symbol: symbol, size: 26)
      Text(symbol).font(.subheadline.weight(.semibold))
      Text(detail).font(.caption).foregroundStyle(Palette.secondaryText).lineLimit(1)
      Spacer(minLength: 6)
      Text(value).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(color)
    }
    .padding(.vertical, 4)
    .padding(.horizontal, 6)
    .background(.white.opacity(isHovered ? 0.1 : 0), in: .rect(cornerRadius: 8))
    .contentShape(.rect)
    .onHover { isHovered = $0 }
    .accessibilityElement(children: .combine)
  }
}
#endif
