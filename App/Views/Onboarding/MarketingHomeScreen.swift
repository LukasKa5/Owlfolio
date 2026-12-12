#if DEBUG
import SwiftData
import SwiftUI
import WidgetKit

/// Development only: an iPhone Home Screen with Dipwise's widgets on the Dipwise wallpaper, filled from the demo
/// portfolio, for the App Store's widgets screenshot. Launch with `-demoPortfolio -marketingScene home-widgets`.
struct MarketingHomeScreen: View {
  /// One widget alone, by name ("portfolio", "nvda", "plans", "portfolio-large"), instead of the Home Screen.
  var solo: String?
  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @Environment(\.modelContext) private var modelContext
  @State private var isReady = false

  private typealias Metrics = HomeScreenMetrics

  var body: some View {
    if let solo {
      soloWidget(solo)
    } else {
      homeScreen
    }
  }

  /// One widget, three times its Home Screen size, alone on plain white with no shadow, so it cuts out cleanly.
  private func soloWidget(_ name: String) -> some View {
    ZStack {
      Color.white
      if isReady {
        let targets = TargetSnapshotStore.loadTargets()
        let statuses = TargetStatus.sorted(targets: targets, quotes: quotes.quotes)
        Group {
          switch name {
          case "nvda":
            widget(size: CGSize(width: Metrics.small, height: Metrics.small)) {
              StockPlanWidgetView(entry: StockPlanEntry(date: .now, symbol: "NVDA", quote: quotes["NVDA"], targets: statuses.map(\.target).filter { $0.symbol == "NVDA" }),
                                  previewFamily: .systemSmall)
            }
          case "plans":
            widget(size: CGSize(width: Metrics.wide, height: Metrics.wide * 382 / 364)) {
              PlansWidgetView(entry: PlansEntry(date: .now, statuses: statuses), previewFamily: .systemLarge)
            }
          case "portfolio-large":
            widget(size: CGSize(width: Metrics.wide, height: Metrics.wide * 382 / 364)) {
              PortfolioWidgetView(entry: PortfolioProvider.entry(quotes: quotes.quotes), previewFamily: .systemLarge)
            }
          default:
            widget(size: CGSize(width: Metrics.wide, height: Metrics.small)) {
              PortfolioWidgetView(entry: PortfolioProvider.entry(quotes: quotes.quotes), previewFamily: .systemMedium)
            }
          }
        }
        .scaleEffect(1.15)
      }
    }
    .ignoresSafeArea()
    .task {
      SnapshotPublisher.publish(context: modelContext)
      await quotes.refresh(symbols: holdings.map(\.symbol) + [Benchmark.symbol])
      isReady = true
    }
  }

  private func widget(size: CGSize, @ViewBuilder content: () -> some View) -> some View {
    content()
      .padding(16)
      .frame(width: size.width, height: size.height)
      .background(Glance.background)
      .clipShape(.rect(cornerRadius: 24, style: .continuous))
  }

  private var homeScreen: some View {
    ZStack(alignment: .top) {
      DipwiseWallpaper()
      if isReady {
        let targets = TargetSnapshotStore.loadTargets()
        let statuses = TargetStatus.sorted(targets: targets, quotes: quotes.quotes)
        // The same page as the intro's Home Screen: one wide widget, one small one beside four apps, a row of apps
        // and the Dock.
        HomeScreenPage(showsWholePage: true) {
          tile(size: CGSize(width: Metrics.wide, height: Metrics.small)) {
            PortfolioWidgetView(entry: PortfolioProvider.entry(quotes: quotes.quotes), previewFamily: .systemMedium)
          }
        } small: {
          tile(size: CGSize(width: Metrics.small, height: Metrics.small)) {
            StockPlanWidgetView(entry: StockPlanEntry(date: .now, symbol: "NVDA", quote: quotes["NVDA"], targets: statuses.map(\.target).filter { $0.symbol == "NVDA" }),
                                previewFamily: .systemSmall)
          }
        }
        .padding(.top, 72)
        .padding(.bottom, 20)
        .frame(maxHeight: .infinity)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .ignoresSafeArea()
    .task {
      SnapshotPublisher.publish(context: modelContext)
      await quotes.refresh(symbols: holdings.map(\.symbol) + [Benchmark.symbol])
      isReady = true
    }
  }

  /// 9:41 on the screenshot day, with the market open.
  private var marketMoment: Date {
    let day = QuoteService.marketingDate ?? .now
    return Calendar.current.date(bySettingHour: 9, minute: 41, second: 0, of: day) ?? day
  }

  /// The flock's picks around the demo portfolio's own prices, so every screenshot tells the same day.
  private var flockSnapshot: FlockSnapshot {
    func pick(_ symbol: String, name: String, low: Double, high: Double, conviction: Int, watchers: Int) -> FlockSnapshot.Pick? {
      guard let quote = quotes[symbol] else { return nil }
      return FlockSnapshot.Pick(symbol: symbol, name: name, price: quote.price, currency: quote.currency,
                                zoneLower: quote.price * low, zoneUpper: quote.price * high, conviction: conviction, watchers: watchers)
    }
    return FlockSnapshot(
      picks: [
        pick("AMZN", name: "Amazon", low: 0.95, high: 1.01, conviction: 84, watchers: 412),
        pick("NVDA", name: "NVIDIA", low: 0.9, high: 0.97, conviction: 79, watchers: 386),
        pick("AAPL", name: "Apple", low: 0.88, high: 0.95, conviction: 71, watchers: 351),
      ].compactMap { $0 },
      trending: [
        FlockSnapshot.Trend(symbol: "NVDA", alertsThisWeek: 142, buyShare: 0.74),
        FlockSnapshot.Trend(symbol: "AMZN", alertsThisWeek: 118, buyShare: 0.69),
        FlockSnapshot.Trend(symbol: "TSLA", alertsThisWeek: 96, buyShare: 0.41),
      ],
      bullShare: 0.64,
      investors: 2_480,
      alertsThisWeek: 1_312,
      updatedAt: .now
    )
  }

  /// A widget at its real Home Screen size, with no name under it, as iOS's large icons show them.
  private func tile(size: CGSize, @ViewBuilder content: () -> some View) -> some View {
    content()
      .padding(16)
      .frame(width: size.width, height: size.height)
      .background(Glance.background)
      // Clipped, so a widget's own full-bleed background never spills past its tile.
      .clipShape(.rect(cornerRadius: 24, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.12), lineWidth: 1)
      }
      .shadow(color: .black.opacity(0.3), radius: 14, y: 6)
  }

}
#endif
