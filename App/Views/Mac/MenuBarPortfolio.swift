#if os(macOS)
import Charts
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
  @AppStorage("menuBar.range") private var range = MenuBarRange.month
  @AppStorage("menuBar.section") private var section = MenuBarSection.movers
  @State private var hovered: Int?
  @State private var isRefreshing = false

  var body: some View {
    let summary = PortfolioSummary(holdings: holdings, quotes: quotes.quotes, baseCurrency: quotes.baseCurrency, convert: quotes.toBase, intraday: quotes.intraday)
    VStack(alignment: .leading, spacing: 14) {
      if summary.hasPositions {
        chartSection(summary)
        stats(summary)
      } else {
        HStack(alignment: .top) {
          Text("Add a stock in Dipwise, and it shows up here.")
            .font(.subheadline)
            .foregroundStyle(.secondary)
          Spacer(minLength: 8)
          owl(summary)
        }
      }
      if !holdings.isEmpty {
        Picker("Show", selection: $section) {
          ForEach(MenuBarSection.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .frame(maxWidth: .infinity)
        rows(summary)
      }
      Divider()
      footer
    }
    .padding(16)
    .frame(width: 340)
    // The same navy as the icon, the hero cards and the Live Activity.
    .background(Brand.nightMiddle)
    .environment(\.colorScheme, .dark)
    .task { await refresh() }
    .task(id: range) {
      if range.period.isIntraday { await quotes.loadIntraday(symbols: holdings.map(\.symbol)) }
    }
  }

  // MARK: Portfolio

  private func owl(_ summary: PortfolioSummary) -> some View {
    LivelyOwl(mood: OwlMood.current(dayChange: summary.dayChange, isAwake: OwlWake.shared.isAwake))
      .frame(width: 58, height: 67)
      .accessibilityLabel("Dippy")
  }

  private func chartSection(_ summary: PortfolioSummary) -> some View {
    let history = summary.history(period: range.period)
    let selected = hovered.flatMap { history.values.indices.contains($0) ? $0 : nil }
    let change = (history.values.first ?? 0) > 0 ? (history.values.last ?? 0) / history.values[0] - 1 : 0
    return VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .top) {
        VStack(alignment: .leading, spacing: 2) {
          if let selected, history.dates.indices.contains(selected) {
            Text(history.dates[selected].formatted(range.period.isIntraday ? .dateTime.hour().minute() : .dateTime.month().day()))
              .font(.subheadline)
              .foregroundStyle(.secondary)
            Text(quotes.formatBase(history.values[selected]))
              .font(.title.bold().monospacedDigit())
          } else {
            Text("Portfolio")
              .font(.subheadline)
              .foregroundStyle(.secondary)
            Text(quotes.formatBase(summary.totalValue))
              .font(.title.bold().monospacedDigit())
          }
          Text("\(summary.dayChange.formatted(.percent.precision(.fractionLength(2)).sign(strategy: .always()))) today")
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundStyle(summary.dayChange >= 0 ? Palette.buy : Palette.sell)
        }
        .lineLimit(1)
        Spacer(minLength: 8)
        owl(summary)
      }
      if history.values.count > 1 {
        MenuBarChart(values: history.values, hovered: $hovered)
          .frame(height: 70)
      }
      HStack(spacing: 8) {
        Picker("Period", selection: $range) {
          ForEach(MenuBarRange.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .frame(maxWidth: .infinity)
        Text(change.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())))
          .font(.caption.weight(.bold).monospacedDigit())
          .foregroundStyle(change >= 0 ? Palette.buy : Palette.sell)
          .frame(minWidth: 48, alignment: .trailing)
      }
    }
  }

  private func stats(_ summary: PortfolioSummary) -> some View {
    HStack(spacing: 8) {
      stat((summary.dayChangeAmount >= 0 ? "+" : "") + quotes.formatBase(summary.dayChangeAmount), "Today")
      stat(summary.totalReturn.map { $0.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())) } ?? "–", "Total return")
      stat(quotes.formatBase(summary.annualDividendIncome), "Dividends / yr")
    }
  }

  private func stat(_ value: String, _ label: LocalizedStringKey) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(value)
        .font(.subheadline.bold().monospacedDigit())
        .lineLimit(1)
        .minimumScaleFactor(0.7)
      Text(label)
        .font(.caption2.weight(.semibold))
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(8)
    .background(.white.opacity(0.08), in: .rect(cornerRadius: 10))
    .accessibilityElement(children: .combine)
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
        if outlook.items.isEmpty {
          hint("No earnings coming up for your stocks.")
        } else {
          Text("Expected per share")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, 6)
        }
        ForEach(outlook.items.prefix(5), id: \.symbol) { item in
          row(item.symbol, item.report.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()),
              item.report.estimate.map { $0.formatted(.currency(code: quotes[item.symbol]?.currency ?? "USD")) } ?? "–", .primary)
        }
      }
    }
  }

  private func hint(_ text: LocalizedStringKey) -> some View {
    Text(text)
      .font(.subheadline)
      .foregroundStyle(.secondary)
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

  // MARK: Actions

  private var footer: some View {
    VStack(alignment: .leading, spacing: 10) {
      if let updated = quotes.lastUpdated {
        Text("Updated \(updated.formatted(date: .omitted, time: .shortened)) · Prices are 15 minutes delayed.")
          .font(.caption2)
          .foregroundStyle(.secondary)
      }
      HStack(spacing: 12) {
        Button("Open Dipwise", action: openMain)
          .buttonStyle(.dipwisePrimary)
        Spacer()
        Button("Add Stock", systemImage: "plus") {
          Router.shared.selectedTab = .home
          Router.shared.addStockRequests += 1
          openMain()
        }
        Button("Refresh", systemImage: "arrow.clockwise") {
          Task { await refresh() }
        }
        .disabled(isRefreshing)
        Menu("More", systemImage: "ellipsis") {
          Toggle("Show value in the menu bar", isOn: $showsValue)
          Divider()
          Button("Quit") { NSApp.terminate(nil) }
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .fixedSize()
      }
      .labelStyle(.iconOnly)
      .buttonStyle(.plain)
      .font(.body.weight(.semibold))
    }
  }

  private func openMain() {
    NSApp.activate()
    openWindow(id: "main")
    dismiss()
  }

  private func refresh() async {
    isRefreshing = true
    await MarketMonitor.refresh(context: modelContext, quotes: quotes, flock: flock)
    await EarningsStore.shared.load(symbols: holdings.map(\.symbol))
    isRefreshing = false
  }
}

enum MenuBarRange: String, CaseIterable, Identifiable {
  case day, week, month, year

  var id: Self { self }
  var title: LocalizedStringKey {
    switch self {
    case .day: "1D"
    case .week: "1W"
    case .month: "1M"
    case .year: "1Y"
    }
  }
  var period: ChartPeriod {
    switch self {
    case .day: .preset(.day)
    case .week: .preset(.week)
    case .month: .preset(.month)
    case .year: .preset(.year)
    }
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

/// The portfolio's line. Hovering reads out any point on it.
private struct MenuBarChart: View {
  var values: [Double]
  @Binding var hovered: Int?

  var body: some View {
    let tint = (values.last ?? 0) >= (values.first ?? 0) ? Palette.buy : Palette.sell
    let low = values.min() ?? 0, high = values.max() ?? 1
    Chart {
      ForEach(Array(values.enumerated()), id: \.offset) { index, value in
        AreaMark(x: .value("Day", index), yStart: .value("Low", low), yEnd: .value("Value", value))
          .foregroundStyle(tint.opacity(0.15))
        LineMark(x: .value("Day", index), y: .value("Value", value))
          .foregroundStyle(tint)
          .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
      }
      if let hovered, values.indices.contains(hovered) {
        RuleMark(x: .value("Day", hovered))
          .foregroundStyle(.white.opacity(0.4))
        PointMark(x: .value("Day", hovered), y: .value("Value", values[hovered]))
          .foregroundStyle(.white)
      }
    }
    .chartXAxis(.hidden)
    .chartYAxis(.hidden)
    .chartYScale(domain: low...max(high, low + 0.01))
    .chartOverlay { proxy in
      Rectangle()
        .fill(.clear)
        .contentShape(.rect)
        .onContinuousHover { phase in
          switch phase {
          case .active(let location):
            hovered = proxy.value(atX: location.x, as: Int.self)
          case .ended:
            hovered = nil
          }
        }
    }
    .accessibilityHidden(true)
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
      Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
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
