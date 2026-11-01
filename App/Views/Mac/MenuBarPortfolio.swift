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
  @Environment(\.modelContext) private var modelContext
  @Environment(FlockService.self) private var flock
  @AppStorage(MenuBarSetting.showsValueKey) private var showsValue = false

  var body: some View {
    let summary = PortfolioSummary(holdings: holdings, quotes: quotes.quotes, baseCurrency: quotes.baseCurrency, convert: quotes.toBase)
    VStack(alignment: .leading, spacing: 14) {
      if summary.hasPositions {
        VStack(alignment: .leading, spacing: 2) {
          Text("Portfolio").font(.subheadline).foregroundStyle(.secondary)
          Text(quotes.formatBase(summary.totalValue)).font(.title.bold().monospacedDigit())
          Text("\(summary.dayChange.formatted(.percent.precision(.fractionLength(2)).sign(strategy: .always()))) today")
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundStyle(summary.dayChange >= 0 ? Palette.buy : Palette.sell)
        }
        section("Biggest moves") {
          ForEach(Array(summary.positions.sorted { abs($0.quote.change) > abs($1.quote.change) }.prefix(5))) { position in
            row(position.holding.symbol, position.quote.formatted(position.quote.price),
                position.quote.change.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())),
                position.quote.change >= 0 ? Palette.buy : Palette.sell)
          }
        }
      }
      let plans = Array(summary.nearestAlerts.prefix(3))
      if !plans.isEmpty {
        section("Closest plans") {
          ForEach(plans) { alert in
            if let quote = quotes[alert.symbol], let distance = alert.distance(for: quote) {
              row(alert.symbol, alert.kind.title, distance == 0 ? String(localized: "Now") : distance.formatted(.percent.precision(.fractionLength(1))),
                  alert.kind.side.color)
            }
          }
        }
      }
      if !summary.hasPositions && plans.isEmpty {
        Text("Add a stock in Dipwise, and it shows up here.")
          .font(.subheadline)
          .foregroundStyle(.secondary)
      }
      Divider()
      Toggle("Show value in the menu bar", isOn: $showsValue)
        .font(.subheadline)
      HStack {
        Button("Open Dipwise") {
          NSApp.activate()
          openWindow(id: "main")
        }
        .buttonStyle(.dipwisePrimary)
        Spacer()
        Button("Quit") { NSApp.terminate(nil) }
      }
    }
    .padding(16)
    .frame(width: 300)
    // The same navy as the icon, the hero cards and the Live Activity.
    .background(Brand.nightMiddle)
    .environment(\.colorScheme, .dark)
    .task { await MarketMonitor.refresh(context: modelContext, quotes: quotes, flock: flock) }
  }

  private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
      content()
    }
  }

  private func row(_ symbol: String, _ detail: String, _ value: String, _ color: Color) -> some View {
    HStack(spacing: 10) {
      TickerBadge(symbol: symbol, size: 24)
      Text(symbol).font(.subheadline.weight(.semibold))
      Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
      Spacer(minLength: 6)
      Text(value).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(color)
    }
    .accessibilityElement(children: .combine)
  }
}
#endif
