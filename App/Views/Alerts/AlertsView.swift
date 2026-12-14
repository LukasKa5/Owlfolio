import StoreKit
import Charts
import SwiftData
import SwiftUI

/// Every alert, shown as one card per stock with its price, chart, and zones up front.
struct AlertsView: View {
  private enum Filter: String, CaseIterable, Identifiable {
    case active = "Active"
    case buy = "Buy"
    case sell = "Sell"
    case smart = "Smart"
    case history = "History"
    var id: Self { self }
  }

  private enum Sort: String, CaseIterable, Identifiable {
    case closest = "Closest to trigger"
    case newest = "Newest"
    case symbol = "Stock A–Z"
    case change = "Today's move"
    var id: Self { self }
  }

  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @Environment(SubscriptionManager.self) private var subscription
  @Environment(FlockService.self) private var flock
  @Environment(\.modelContext) private var modelContext
  @Environment(Router.self) private var router
  @Environment(\.requestReview) private var requestReview
  @AppStorage("alertsSort") private var sortRaw = Sort.closest.rawValue
  @State private var filter: Filter = .active
  @State private var planHolding: Holding?
  @State private var showsPaywall = false
  /// The locked feature whose explainer is showing.
  @State private var tour: LockedFeature?
  @State private var search = ""
  /// Alerts that fired since the history was last opened, marked New for this visit.
  @State private var newlyFired: Set<UUID> = []
  @State private var handledHistoryRequests = 0
  /// A long history shows its four most recent stocks first.
  @State private var showsAllHistory = false

  private static let historyLimit = 4

  private var sort: Sort { Sort(rawValue: sortRaw) ?? .closest }

  private func matches(_ alert: PriceAlert) -> Bool {
    switch filter {
    case .history: !alert.isActive
    case .active: alert.isActive
    case .buy: alert.isActive && alert.kind.side == .buy
    case .sell: alert.isActive && alert.kind.side == .sell
    case .smart: alert.isActive && alert.kind.isSmart
    }
  }

  private func distance(of alert: PriceAlert) -> Double {
    quotes[alert.symbol].flatMap { alert.distance(for: $0) } ?? .infinity
  }

  private var groups: [(holding: Holding, alerts: [PriceAlert])] {
    let searched = search.isEmpty ? holdings : holdings.filter {
      $0.symbol.localizedCaseInsensitiveContains(search) || $0.name.localizedCaseInsensitiveContains(search)
    }
    let result = searched.compactMap { holding -> (Holding, [PriceAlert])? in
      let alerts = (holding.alerts ?? []).filter(matches).sorted { lhs, rhs in
        filter == .history ? (lhs.triggeredAt ?? lhs.createdAt) > (rhs.triggeredAt ?? rhs.createdAt) : distance(of: lhs) < distance(of: rhs)
      }
      // Show stocks without alerts too in the Active view, so they can get a plan.
      if alerts.isEmpty && filter != .active { return nil }
      return (holding, alerts)
    }
    switch sort {
    case .symbol: return result.sorted { $0.0.symbol < $1.0.symbol }
    case .newest: return result.sorted { ($0.1.first?.createdAt ?? .distantPast) > ($1.1.first?.createdAt ?? .distantPast) }
    case .change: return result.sorted { abs(quotes[$0.0.symbol]?.change ?? 0) > abs(quotes[$1.0.symbol]?.change ?? 0) }
    case .closest: return result.sorted { ($0.1.first.map(distance) ?? .infinity) < ($1.1.first.map(distance) ?? .infinity) }
    }
  }

  /// One column on iPhone and iPad, two in a big Mac window.
  private static var cardColumns: [GridItem] {
    #if os(macOS)
    [GridItem(.adaptive(minimum: 470), spacing: 18, alignment: .top)]
    #else
    [GridItem(.flexible(), alignment: .top)]
    #endif
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          filterBar

          if !subscription.isPro {
            FreePlanUsage(used: holdings.flatMap(\.activeAlerts).count) { tour = .alerts }
              .padding(16)
              .cardStyle()
          }

          if holdings.isEmpty {
            ContentUnavailableView("No Alerts Yet", systemImage: "bell.badge", description: Text("Add a stock, then set a green buy zone or a red sell zone. Dippy watches it day and night."))
              .padding(.top, 40)
          } else if groups.isEmpty {
            if search.isEmpty {
              EmptyHint(systemImage: "clock.arrow.circlepath", text: filter == .history ? "Alerts that fire will appear here." : "No alerts match this filter.")
            } else {
              ContentUnavailableView.search(text: search)
            }
          }

          alertCards
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 32)
        .dipwiseContentWidth()
      }
      .swipeActionsContainerIfAvailable()
      .background(Palette.canvas)
      .navigationTitle("Alerts")
      // The same search as Watchlist and Flock, in the same place.
      .searchable(text: $search, prompt: "Search your alerts")
      .toolbar {
        ToolbarItem(placement: .dipwiseLeading) {
          Menu("Sort", systemImage: "arrow.up.arrow.down") {
            Picker("Sort by", selection: $sortRaw.animation(.smooth)) {
              ForEach(Sort.allCases) { Text($0.rawValue).tag($0.rawValue) }
            }
          }
        }
        ToolbarItem(placement: .dipwiseTrailing) {
          NavigationLink(value: HomeScreen.insights) {
            Label("Insights", systemImage: "chart.bar.xaxis")
          }
        }
      }
      .refreshable { await MarketMonitor.refresh(context: modelContext, quotes: quotes, flock: flock) }
      .dipwiseHomeScreens()
      .task(id: router.alertHistoryRequests) { openHistoryIfAsked() }
      .onChange(of: filter) { _, newFilter in
        if newFilter == .history { markFiredAsSeen() } else { showsAllHistory = false }
      }
      .dipwiseSheet(item: $planHolding) { holding in PlanBuilderView(holding: holding) }
      .dipwiseSheet(isPresented: $showsPaywall) { PaywallView() }
    .dipwiseSheet(item: $tour) { ProFeatureTour(feature: $0) }
      #if DEBUG
      .task {
        // Development only: `-show alert-plan` opens that sheet, for screenshots.
        if Router.startSheet == "alert-plan" { planHolding = holdings.first }
      }
      #endif
    }
  }

  /// One card per stock; a long history starts with its most recent stocks.
  @ViewBuilder
  private var alertCards: some View {
    let all = groups
    let isHistory = filter == .history
    if isHistory && !all.isEmpty {
      historyHint
    }

    let shown = isHistory && !showsAllHistory ? Array(all.prefix(Self.historyLimit)) : all
    LazyVGrid(columns: Self.cardColumns, spacing: 18) {
    ForEach(shown, id: \.holding.id) { group in
      StockAlertsCard(
        holding: group.holding,
        quote: quotes[group.holding.symbol],
        alerts: group.alerts,
        showsOdds: subscription.isPro,
        edit: { alert in
          planHolding = group.holding
        },
        add: { addAlert(for: group.holding) },
        plan: { planHolding = group.holding },
        delete: delete,
        rearm: rearm,
        newlyFired: newlyFired
      )
      .dipwiseHoverLift(cornerRadius: 26)
    }
    }
    if isHistory && all.count > Self.historyLimit {
      ShowAllButton(isExpanded: $showsAllHistory)
    }
  }

  /// What the two choices on a fired alert do, said once above the history.
  private var historyHint: some View {
    Label {
      Text("**Alert Me Again** turns an alert back on, so Dippy tells you the next time the price gets there. **Delete** removes it for good.")
        .font(.footnote)
        .foregroundStyle(Palette.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
    } icon: {
      Image(systemName: "clock.arrow.circlepath")
        .foregroundStyle(Palette.buy)
    }
    .padding(.horizontal, 4)
  }

  /// Home's fired-alerts row asked for the history.
  private func openHistoryIfAsked() {
    guard router.alertHistoryRequests != handledHistoryRequests else { return }
    handledHistoryRequests = router.alertHistoryRequests
    search = ""
    if filter == .history { markFiredAsSeen() } else { withAnimation(.snappy) { filter = .history } }
  }

  /// Opening the history counts as seeing what fired: those alerts leave Home's row and are marked New here until
  /// the history is opened again.
  private func markFiredAsSeen() {
    let unseen = holdings.flatMap { $0.alerts ?? [] }.filter { !$0.isActive && $0.triggeredAt != nil && $0.seenAt == nil }
    guard !unseen.isEmpty else { return }
    newlyFired = Set(unseen.map(\.id))
    for alert in unseen { AlertActions.settle(alert) }
    try? modelContext.save()
  }

  private var filterBar: some View {
    ScrollView(.horizontal) {
      HStack(spacing: 8) {
        ForEach(Filter.allCases) { item in
          let isSelected = filter == item
          Button {
            withAnimation(.snappy) { filter = item }
          } label: {
            Text(LocalizedStringKey(item.rawValue))
              .font(.subheadline.weight(.semibold))
              .padding(.horizontal, 16)
              .frame(minHeight: 44)
              .foregroundStyle(isSelected ? AnyShapeStyle(Palette.onTint) : AnyShapeStyle(.primary))
              .background(isSelected ? AnyShapeStyle(Palette.buy) : AnyShapeStyle(Palette.card), in: .capsule)
              .overlay { Capsule().strokeBorder(.quaternary, lineWidth: isSelected ? 0 : 1) }
              .contentShape(.capsule)
          }
          .buttonStyle(.plain)
          .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
      }
    }
    .scrollIndicators(.never)
    .scrollClipDisabled()
    .padding(.top, 8)
    .sensoryFeedback(.selection, trigger: filter)
  }

  private func addAlert(for holding: Holding) {
    if AlertLimits.canAddAlert(in: modelContext, isPro: subscription.isPro) {
      planHolding = holding
    } else {
      tour = .alerts
    }
  }

  private func delete(_ alert: PriceAlert) {
    Task { await flock.withdraw(alert) }
    let holding = alert.holding
    withAnimation(.smooth) {
      modelContext.delete(alert)
      // A stock kept only for its alerts goes with its last one: it's on neither the watchlist nor the portfolio.
      if let holding, !holding.isWatched, !holding.isOwned, (holding.alerts ?? []).allSatisfy({ $0.id == alert.id }) {
        modelContext.delete(holding)
      }
    }
    try? modelContext.save()
    SnapshotPublisher.publish(context: modelContext)
  }

  private func rearm(_ alert: PriceAlert) {
    guard AlertLimits.canAddAlert(in: modelContext, isPro: subscription.isPro) else {
      tour = .alerts
      return
    }
    withAnimation(.smooth) { alert.rearm(currentPrice: quotes[alert.symbol]?.price ?? alert.priceAtCreation) }
    try? modelContext.save()
    SnapshotPublisher.publish(context: modelContext)
    ToastCenter.shared.show("Dippy will tell you next time", systemImage: "bell.fill")
    askForRatingIfDue()
  }

  /// The one moment to ask for a rating: right after Dippy's alert worked and the user decided what's next.
  private func askForRatingIfDue() {
    #if DEBUG
    if DemoPortfolio.isRequested { return }
    #endif
    guard ReviewMoment.isDue(in: modelContext) else { return }
    Task {
      try? await Task.sleep(for: .seconds(1.5))
      requestReview()
    }
  }
}

/// One stock and all of its alerts.
private struct StockAlertsCard: View {
  var holding: Holding
  var quote: Quote?
  var alerts: [PriceAlert]
  var showsOdds: Bool
  var edit: (PriceAlert) -> Void
  var add: () -> Void
  var plan: () -> Void
  var delete: (PriceAlert) -> Void
  var rearm: (PriceAlert) -> Void
  var newlyFired: Set<UUID> = []
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      NavigationLink(value: holding.symbol) {
        VStack(alignment: .leading, spacing: 12) {
          // Side by side normally; at accessibility text sizes the price moves under the name, so neither is squeezed out.
          let stacks = dynamicTypeSize.isAccessibilitySize
          let layout = stacks ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
          layout {
            HStack(spacing: 12) {
              TickerBadge(symbol: holding.symbol, size: 48)
              VStack(alignment: .leading, spacing: 2) {
                Text(holding.symbol)
                  .font(.title3.bold())
                Text(holding.name.companyShortName)
                  .font(.subheadline)
                  .foregroundStyle(Palette.secondaryText)
                  .lineLimit(stacks ? nil : 2)
                  .fixedSize(horizontal: false, vertical: true)
              }
              .layoutPriority(1)
              if stacks { Spacer(minLength: 0) }
            }
            // The name takes whatever the price leaves, so a long one wraps between words instead of breaking mid-word.
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 12) {
              if let quote {
                VStack(alignment: stacks ? .leading : .trailing, spacing: 2) {
                  Text(quote.formatted(quote.price))
                    .lineLimit(1)
                    .dipwiseScale(0.5)
                    .font(.title3.bold().monospacedDigit())
                  ChangeBadge(change: quote.change)
                }
              }
              if stacks { Spacer(minLength: 0) }
              DisclosureChevron()
            }
            .layoutPriority(2)
          }
          if let quote {
            // Straight on the card, one color throughout.
            MiniPlanChart(quote: quote, buyZone: holding.buyZone, sellZone: holding.sellZone)
              .frame(height: 76)
          }
        }
        .padding(16)
        .contentShape(.rect)
      }
      .buttonStyle(.plain)

      Divider().padding(.horizontal, 16)

      if alerts.isEmpty {
        Text("No alerts yet for \(holding.symbol).")
          .font(.subheadline)
          .foregroundStyle(Palette.secondaryText)
          .padding(.horizontal, 18)
          .padding(.vertical, 12)
      }

      FoldedAlertList(alerts: alerts, quote: quote, delete: delete) { alert in
        VStack(alignment: .leading, spacing: 0) {
          Button {
            edit(alert)
          } label: {
            AlertRow(alert: alert, quote: quote, showsOdds: showsOdds, isNew: newlyFired.contains(alert.id))
          }
          .buttonStyle(.plain)
          // A fired alert says plainly what can happen next: watch again, or go for good.
          if !alert.isActive {
            HStack(spacing: 10) {
              Button { rearm(alert) } label: {
                Label("Alert Me Again", systemImage: "bell.fill")
                  .font(.subheadline.weight(.semibold))
                  .lineLimit(1)
                  .dipwiseScale(0.8)
                  .frame(maxWidth: .infinity, minHeight: 44)
                  .foregroundStyle(Palette.onTint)
                  .background(Palette.buy, in: .capsule)
                  .contentShape(.capsule)
              }
              .buttonStyle(.plain)
              Button(role: .destructive) { delete(alert) } label: {
                Label("Delete", systemImage: "trash")
                  .font(.subheadline.weight(.semibold))
                  .lineLimit(1)
                  .dipwiseScale(0.8)
                  .frame(maxWidth: .infinity, minHeight: 44)
                  .foregroundStyle(Palette.sell)
                  .background(Palette.sell.opacity(0.12), in: .capsule)
                  .contentShape(.capsule)
              }
              .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
          }
        }
        .contextMenu {
          if alert.isActive {
            Button("Edit", systemImage: "pencil") { edit(alert) }
          }
          if !alert.isActive {
            Button("Alert Me Again", systemImage: "bell") { rearm(alert) }
          }
          Button("Delete", systemImage: "trash", role: .destructive) { delete(alert) }
        }
        // The same choices for VoiceOver and Switch Control, without opening a menu first.
        .accessibilityAction(named: "Edit") { edit(alert) }
        .accessibilityActions {
          if !alert.isActive {
            Button("Alert Me Again") { rearm(alert) }
          }
          Button("Delete", role: .destructive) { delete(alert) }
        }
      }

      // Filled like the selected filter above: deep green with white text in light mode, mint with ink in dark.
      Button(action: plan) {
        Label("Add alerts", systemImage: "plus")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(Palette.onTint)
          .frame(maxWidth: .infinity, minHeight: 44)
          .background(Palette.buy, in: .capsule)
          .contentShape(.capsule)
      }
      .buttonStyle(.plain)
      .padding(12)
    }
    .cardStyle(cornerRadius: 26)
  }
}

/// A compact price chart with the stock's buy zone in green and sell zone in red.
private struct MiniPlanChart: View {
  var quote: Quote
  var buyZone: PriceAlert?
  var sellZone: PriceAlert?

  var body: some View {
    let values = Array(quote.closes.suffix(44))
    let zones = [buyZone, sellZone].compactMap { $0 }
    let bounds = values + zones.flatMap { [$0.targetPrice, max($0.targetPrice, $0.upperPrice)] }
    let isUp = (values.last ?? 0) >= (values.first ?? 0)
    Chart {
      ForEach(zones) { zone in
        RectangleMark(yStart: .value("Low", zone.targetPrice), yEnd: .value("High", max(zone.targetPrice * 1.003, zone.upperPrice)))
          .foregroundStyle(zone.kind.side.color.opacity(0.18))
      }
      ForEach(Array(values.enumerated()), id: \.offset) { index, value in
        LineMark(x: .value("Day", index), y: .value("Price", value))
          .foregroundStyle(isUp ? Palette.gain : Palette.loss)
          .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
          .interpolationMethod(.monotone)
      }
      if let last = values.last {
        PointMark(x: .value("Day", values.count - 1), y: .value("Price", last))
          .symbolSize(50)
          .foregroundStyle(isUp ? Palette.gain : Palette.loss)
      }
    }
    .chartXAxis(.hidden)
    .chartYAxis(.hidden)
    .chartYScale(domain: (bounds.min() ?? 0) * 0.99...(bounds.max() ?? 1) * 1.01)
    .accessibilityHidden(true)
  }
}

private struct AlertRow: View {
  var alert: PriceAlert
  var quote: Quote?
  var showsOdds: Bool
  var isNew = false

  var body: some View {
    let tint = alert.kind.side.color
    let distance = quote.flatMap { alert.distance(for: $0) }
    HStack(spacing: 12) {
      Image(systemName: alert.kind.systemImage)
        .font(.subheadline.weight(.bold))
        .foregroundStyle(tint)
        .frame(width: 36, height: 36)
        .background(tint.opacity(0.14), in: .circle)
      VStack(alignment: .leading, spacing: 4) {
        Text(alert.summary(for: quote))
          .font(.subheadline.weight(.semibold))
          .fixedSize(horizontal: false, vertical: true)
        if alert.isActive {
          // The distance is the percentage on the right; a bar repeating it only crowded the card.
          if showsOdds, let quote, let odds = AlertOdds(rule: alert.rule, quote: quote), (distance ?? 1) > 0 {
            Label(odds.headline, systemImage: "dice")
              .font(.caption)
              .foregroundStyle(Palette.amberText)
          }
        } else if let price = alert.triggeredPrice {
          // One line when it fits, the change under the price when it doesn't, never squeezed.
          ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
              Text("Fired at \(quote?.formatted(price) ?? price.formatted())")
              if let quote { ChangeBadge(change: quote.price / price - 1, caption: "since") }
            }
            .fixedSize()
            VStack(alignment: .leading, spacing: 2) {
              Text("Fired at \(quote?.formatted(price) ?? price.formatted())")
              if let quote { ChangeBadge(change: quote.price / price - 1, caption: "since") }
            }
          }
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
        }
      }
      Spacer(minLength: 6)
      if alert.isActive {
        Text(distance == 0 ? "Now" : distance.map { $0.formatted(.percent.precision(.fractionLength(1))) } ?? "—")
          .font(.subheadline.bold().monospacedDigit())
          .foregroundStyle(distance == 0 || (distance ?? 1) < 0.035 ? tint : .secondary)
      } else if let triggeredAt = alert.triggeredAt {
        VStack(alignment: .trailing, spacing: 4) {
          if isNew {
            Text("New")
              .font(.caption2.weight(.bold))
              .foregroundStyle(Palette.onTint)
              .padding(.horizontal, 8)
              .padding(.vertical, 3)
              .background(Palette.buy, in: .capsule)
          }
          Text(triggeredAt, format: .relative(presentation: .named))
            .font(.caption)
            .foregroundStyle(Palette.secondaryText)
        }
      }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .contentShape(.rect)
    .accessibilityElement(children: .combine)
  }
}

private struct FreePlanUsage: View {
  var used: Int
  var upgrade: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text("Free plan")
          .font(.headline)
        Spacer()
        Text("\(min(used, FreeTier.maxActiveAlerts)) of \(FreeTier.maxActiveAlerts) alerts")
          .font(.subheadline.monospacedDigit())
          .foregroundStyle(Palette.secondaryText)
      }
      ProgressView(value: Double(min(used, FreeTier.maxActiveAlerts)), total: Double(FreeTier.maxActiveAlerts))
        .tint(Palette.amber)
      Button(action: upgrade) {
        HStack {
          ProBadge()
          Text("Unlimited alerts and your odds for each")
            .font(.subheadline.weight(.semibold))
          Spacer()
          Image(systemName: "chevron.forward")
            .font(.footnote.weight(.semibold))
        }
      }
      .buttonStyle(.plain)
      .foregroundStyle(.tint)
    }
  }
}
