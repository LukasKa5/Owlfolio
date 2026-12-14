import SwiftData
import SwiftUI

struct StockDetailView: View {
  var symbol: String

  @Query private var matches: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @Environment(FlockService.self) private var flock
  @Environment(SubscriptionManager.self) private var subscription
  @Environment(\.modelContext) private var modelContext
  @Environment(\.dismiss) private var dismiss
  @State private var period: ChartPeriod = Self.startPeriod

  /// Development only: `-homePeriod 1mo` opens the stock's chart on that range too, for screenshots.
  private static var startPeriod: ChartPeriod {
    #if DEBUG
    let arguments = ProcessInfo.processInfo.arguments
    if let index = arguments.firstIndex(of: "-homePeriod"), arguments.indices.contains(index + 1),
       let range = ChartRange(rawValue: arguments[index + 1]) { return .preset(range) }
    #endif
    return .preset(.day)
  }
  @State private var fiveYearQuote: Quote?
  @State private var selectedIndex: Int?
  @State private var showsPositionEditor = false
  @State private var showsPlanBuilder = Router.startSheet == "plan"
  /// Set when alerts were started from a stock not watched yet: if none get saved, the stock isn't left behind.
  @State private var addedForAlerts = false
  @State private var showsPaywall = false
  /// A stock that isn't on the watchlist still opens in full, like Apple's Stocks, on a stand-in that's never saved.
  /// It joins the watchlist only when the user taps Add.
  @State private var preview: Holding
  /// The big price grows with Dynamic Type, like the portfolio value on Home.
  @ScaledMetric(relativeTo: .largeTitle) private var priceSize = 40.0

  init(symbol: String) {
    self.symbol = symbol
    _matches = Query(filter: #Predicate<Holding> { $0.symbol == symbol })
    _preview = State(initialValue: Holding(symbol: symbol, name: symbol))
    // Only US stocks and ETFs have a day of 5-minute prices; everything else opens on its week.
    _period = State(initialValue: Self.startPeriod == .preset(.day) ? .preset(MarketData.hasIntradayChart(symbol) ? .day : .week) : Self.startPeriod)
  }

  private var ranges: [ChartRange] {
    MarketData.hasIntradayChart(symbol) ? ChartRange.allCases : ChartRange.allCases.filter { $0 != .day }
  }

  @State private var isFollowing: Bool?
  private var holding: Holding? { matches.first }

  /// "NVIDIA", not "NVIDIA Corporation" and never just "NVDA".
  private var displayName: String {
    let name = quote?.name ?? holding?.name ?? ""
    return name.isEmpty || name == symbol ? (CompanyDirectory.name(for: symbol) ?? symbol) : name.companyShortName
  }
  private var quote: Quote? { quotes[symbol] }
  private func format(_ value: Double) -> String { quote?.formatted(value) ?? value.formatted(.number.precision(.fractionLength(2))) }

  private var series: (values: [Double], dates: [Date]) {
    if period.isIntraday {
      let today = quotes.intraday[symbol].map { ($0.values, $0.dates) } ?? ([], [])
      return HomeView.withFallback(today, value: quote?.price ?? 0, isToday: period == .preset(.day), awaiting: quote?.isAwaitingSession ?? false)
    }
    if period.needsLongHistory(earliestDaily: quote?.dates.first) {
      guard let long = fiveYearQuote else { return ([], []) }
      return period.slice(values: long.closes, dates: long.dates)
    }
    guard let quote else { return ([], []) }
    return period.slice(values: quote.closes, dates: quote.dates)
  }

  @ViewBuilder
  private func followButton(holding: Holding, quote: Quote) -> some View {
    if let alert = holding.buyZone ?? holding.sellZone, ZoneActivityManager.isEnabled {
      let following = isFollowing ?? ZoneActivityManager.isFollowing(symbol)
      // The same switch as the portfolio's Follow Live, for this one stock on its way to the zone.
      let binding = Binding(
        get: { following },
        set: { isOn in
          Task {
            if !isOn {
              await ZoneActivityManager.stop(symbol: symbol)
              isFollowing = false
            } else if (try? ZoneActivityManager.start(symbol: symbol, rule: alert.rule, quote: quote)) != nil {
              isFollowing = true
            }
          }
        }
      )
      FollowLiveCard(subtitle: "\(symbol) on its way to your zone, on the Lock Screen and in the Dynamic Island", isOn: binding)
    }
  }

  var body: some View {
    Group {
      if let holding {
        SmoothLoad(isDataReady: quote != nil, placeholder: StockDetailSkeleton()) { content(for: holding, isPreview: false) }
      } else {
        SmoothLoad(isDataReady: quote != nil, placeholder: StockDetailSkeleton()) { content(for: preview, isPreview: true) }
      }
    }
    .background(Palette.canvas)
    .navigationTitle(symbol)
    .navigationBarTitleDisplayMode(.inline)
    #if os(iOS)
    // The stock's logo and everyday name with its ticker, so nobody has to know what a ticker stands for.
    .toolbar {
      ToolbarItem(placement: .principal) {
        HStack(spacing: 8) {
          TickerBadge(symbol: symbol, size: 26)
          VStack(alignment: .leading, spacing: 0) {
            Text(displayName)
              .font(.subheadline.weight(.semibold))
              .lineLimit(1)
            Text(symbol)
              .font(.caption)
              .foregroundStyle(Palette.secondaryText)
          }
        }
        .accessibilityElement(children: .combine)
      }
    }
    #endif
    .dipwiseSheet(isPresented: $showsPositionEditor, onDismiss: removeIfUnused) {
      if let holding { PositionEditorView(holding: holding) }
    }
    .dipwiseSheet(isPresented: $showsPlanBuilder, onDismiss: removeIfUnused) {
      if let holding { PlanBuilderView(holding: holding) }
    }
    .dipwiseSheet(isPresented: $showsPaywall) { PaywallView() }
    .task(id: IntradayKey(isIntraday: period.isIntraday, symbols: [symbol])) {
      if period.isIntraday { await quotes.keepIntradayFresh(symbols: [symbol]) }
    }
    .task(id: period) {
      guard period.needsLongHistory(earliestDaily: quote?.dates.first), fiveYearQuote == nil else { return }
      fiveYearQuote = try? await QuoteService().quote(for: symbol, fiveYears: true)
    }
    .task(id: quote?.price) {
      if let quote { await flock.load(symbol: symbol, currentPrice: quote.price) }
    }
    // Opened from anywhere (a crowd report, a search, a notification), the page loads its own price if it isn't in
    // yet, so it never waits on a placeholder.
    .task(id: symbol) {
      if quotes[symbol] == nil { await quotes.refresh(symbols: [symbol]) }
    }
  }

  private func content(for holding: Holding, isPreview: Bool) -> some View {
    ScrollViewReader { proxy in
      ScrollView {
        VStack(alignment: .leading, spacing: 28) {
          WideColumns(spacing: 28) {
            header(for: holding)
            if isPreview {
              watchCard
            } else {
              planSection(for: holding).id("plan")
            }
            if let quote {
              // Odds only for zones the price hasn't reached yet.
              let open = { (alert: PriceAlert?) in alert.flatMap { ($0.distance(for: quote) ?? 0) > 0 ? $0.rule : nil } }
              if open(holding.buyZone) != nil || open(holding.sellZone) != nil {
                OddsForecastCard(symbol: symbol, quote: quote, buyZone: open(holding.buyZone), sellZone: open(holding.sellZone), isPro: subscription.isPro)
                  .id("odds")
                followButton(holding: holding, quote: quote)
              }
              // Before any alert too: priced at today's price until there's a buy zone.
              WhatIfCard(holding: holding, quote: quote, zone: open(holding.buyZone))
                .id("whatif")
              DipBacktestCard(symbol: symbol, quote: quote, isPro: subscription.isPro)
                .id("backtest")
              HistoryInsightsCard(symbol: symbol)
                .id("history")
            }
          } trailing: {
            if let quote { keyStats(quote) }
            // A fund shows what it's made of.
            if quote?.assetType.uppercased() == "ETF" { ETFContentsSection(symbol: symbol).id("contents") }
            if holding.isOwned { positionSection(for: holding) }
            if let quote, !quote.dividends.isEmpty { dividendSection(quote, holding: holding) }
            FlockTeaser(symbol: symbol, quote: quote)
          }
          DisclaimerFooter(lastUpdated: quote?.updatedAt)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 32)
        .dipwiseContentWidth()
      }
      .task {
        #if DEBUG
        // Development only: `-scrollToOdds` opens the stock on its Your Odds card, for screenshots.
        let arguments = ProcessInfo.processInfo.arguments
        try? await Task.sleep(for: .seconds(3))
        if arguments.contains("-scrollToOdds") {
          withAnimation(.smooth) { proxy.scrollTo("odds", anchor: UnitPoint(x: 0.5, y: 0.08)) }
        } else if arguments.contains("-scrollToBacktest") {
          withAnimation(.smooth) { proxy.scrollTo("backtest", anchor: UnitPoint(x: 0.5, y: 0.08)) }
        } else if arguments.contains("-scrollToHistory") {
          withAnimation(.smooth) { proxy.scrollTo("history", anchor: UnitPoint(x: 0.5, y: 0.08)) }
        } else if arguments.contains("-scrollToContents") {
          withAnimation(.smooth) { proxy.scrollTo("contents", anchor: UnitPoint(x: 0.5, y: 0.08)) }
        } else if arguments.contains("-scrollToPlan") {
          withAnimation(.smooth) { proxy.scrollTo("plan", anchor: UnitPoint(x: 0.5, y: 0.08)) }
        }
        #endif
      }
    }
    .swipeActionsContainerIfAvailable()
    .refreshable { await quotes.refresh(symbols: [symbol]) }
    .toolbar {
      ToolbarItem(placement: .dipwiseTrailing) {
        // One "…" whether the stock is watched or not: watching is its own choice (the eye), separate from alerts
        // and owning, so setting an alert or adding a position never puts a stock on the watchlist by itself.
        Menu("Options", systemImage: "ellipsis") {
          if isPreview || !holding.isWatched {
            Button("Add to Watchlist", systemImage: "eye") { addToWatchlist() }
          }
          if isPreview {
            Button("Set Alerts", systemImage: "bell.badge") { setAlertsWithoutWatching() }
            Button("I Own It", systemImage: "chart.pie") { ownWithoutWatching() }
          } else {
            Button("Add Alerts", systemImage: "bell.badge") { showsPlanBuilder = true }
            Button(holding.isOwned ? "Edit Position" : "Add Position", systemImage: "chart.pie") { showsPositionEditor = true }
          }
          if !isPreview && holding.isWatched {
            Button("Stop Watching", systemImage: "eye.slash", role: .destructive) { stopWatching(holding) }
              .tint(.red)
          }
        }
      }
    }
  }

  // MARK: Not on the watchlist yet

  /// Where the plan goes on a watched stock: one card that adds it, as watched or owned.
  private var watchCard: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 12) {
        Image(systemName: "binoculars.fill")
          .font(.title3.weight(.semibold))
          .foregroundStyle(Palette.buy)
          .frame(width: 44, height: 44)
          .background(Palette.buy.opacity(0.12), in: .circle)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          Text("Set your price for \(symbol)")
            .font(.headline)
          Text("Choose a buy or sell zone and Dippy watches it for you.")
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
        }
      }
      HStack(spacing: 10) {
        // Straight to the alerts: no need to add the stock to the watchlist first.
        Button {
          setAlertsWithoutWatching()
        } label: {
          Label("Set Alerts", systemImage: "bell.badge.fill")
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 46)
            .foregroundStyle(Palette.onTint)
            .background(Palette.buy, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        Button {
          ownWithoutWatching()
        } label: {
          Label("I Own It", systemImage: "briefcase.fill")
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 46)
            .foregroundStyle(Palette.buy)
            .background(Palette.buy.opacity(0.12), in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
      }
    }
    .padding(18)
    .cardStyle()
  }

  /// Straight to the alerts. The stock is kept only if the user saves an alert, and stays off the watchlist.
  private func setAlertsWithoutWatching() {
    keep(watched: false)
    addedForAlerts = true
    Task { @MainActor in
      await Task.yield()
      showsPlanBuilder = true
    }
  }

  /// Straight to the position. The stock joins Portfolio once shares are saved, without joining the watchlist.
  private func ownWithoutWatching() {
    keep(watched: false)
    addedForAlerts = true
    showsPositionEditor = true
  }

  private func addToWatchlist() {
    if let holding {
      withAnimation(.smooth) { holding.isWatched = true }
    } else {
      keep(watched: true)
    }
    try? modelContext.save()
    SnapshotPublisher.publish(context: modelContext)
    ToastCenter.shared.show("Added to your watchlist", systemImage: "binoculars.fill")
  }

  /// Saves the stock, on the watchlist or only for its alerts and position.
  private func keep(watched: Bool) {
    guard holding == nil else { return }
    let name = quote.map { $0.name.isEmpty ? symbol : $0.name } ?? symbol
    let new = Holding(symbol: symbol, name: name)
    new.isWatched = watched
    withAnimation(.smooth) { modelContext.insert(new) }
    try? modelContext.save()
    SnapshotPublisher.publish(context: modelContext)
  }

  /// Off the watchlist. A stock with alerts or shares stays in Alerts and Portfolio; one with neither goes entirely.
  private func stopWatching(_ holding: Holding) {
    if (holding.alerts ?? []).isEmpty && !holding.isOwned {
      remove(holding)
      return
    }
    withAnimation(.smooth) { holding.isWatched = false }
    try? modelContext.save()
    SnapshotPublisher.publish(context: modelContext)
    ToastCenter.shared.show("Removed from your watchlist", systemImage: "eye.slash")
  }

  /// Alerts opened from a stock that wasn't watched, then closed without any: the stock goes again, as if never added.
  private func removeIfUnused() {
    guard addedForAlerts else { return }
    addedForAlerts = false
    guard let holding, !holding.isWatched, (holding.alerts ?? []).isEmpty, !holding.isOwned else { return }
    withAnimation(.smooth) { modelContext.delete(holding) }
    try? modelContext.save()
    SnapshotPublisher.publish(context: modelContext)
  }

  // MARK: Header

  /// Above the price: on iPhone the bar already shows the logo and name, so this is where it trades; on Mac, the name.
  private func headerCaption(for holding: Holding) -> String {
    #if os(iOS)
    let parts = [quote?.exchange ?? "", quote?.currency ?? ""].filter { !$0.isEmpty }
    return parts.isEmpty ? holding.symbol : parts.joined(separator: " · ")
    #else
    return holding.name
    #endif
  }

  private func header(for holding: Holding) -> some View {
    let series = series
    let selection = selectedIndex.flatMap { series.values.indices.contains($0) ? $0 : nil }
    return VStack(alignment: .leading, spacing: 16) {
      VStack(alignment: .leading, spacing: 4) {
        Text(selection.flatMap { series.dates.indices.contains($0) ? (period.isIntraday ? series.dates[$0].formatted(date: .omitted, time: .shortened) : series.dates[$0].formatted(date: .abbreviated, time: .omitted)) : nil } ?? headerCaption(for: holding))
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(selection == nil ? AnyShapeStyle(Palette.secondaryText) : AnyShapeStyle(.primary))
          .lineLimit(1)
          .dipwiseScale(0.5)
        Text(selection.map { format(series.values[$0]) } ?? quote.map { format($0.price) } ?? "—")
          .font(.system(size: priceSize, weight: .bold, design: .rounded))
          .monospacedDigit()
          .lineLimit(1)
          .dipwiseScale(0.5)
          .contentTransition(.numericText())
        if let quote {
          if let selection, series.values[selection] > 0 {
            ChangeBadge(change: quote.price / series.values[selection] - 1, caption: "since then", positiveColor: Palette.gain, negativeColor: Palette.loss)
          } else if let first = series.values.first, let last = series.values.last, first > 0 {
            if period == .preset(.day) {
              ChangeBadge(change: quote.change, caption: quote.sessionCaption, positiveColor: Palette.gain, negativeColor: Palette.loss)
            } else {
              ChangeBadge(change: last / first - 1, caption: period.isCustom ? "in period" : period.title, positiveColor: Palette.gain, negativeColor: Palette.loss)
            }
          }
          PriceFreshness(symbol: symbol, exchange: quote.exchange, isStale: quote.stale == true)
            .padding(.top, 2)
        }
      }

      if series.values.count > 1 {
        InteractiveChart(
          values: series.values,
          dates: series.dates,
          lineColor: period == .preset(.day) ? quote.map { $0.change >= 0 ? Palette.gain : Palette.loss } : nil,
          owlSize: 44,
          selectedIndex: $selectedIndex
        )
        .frame(height: 230)
      } else {
        ProgressView()
          .frame(maxWidth: .infinity, minHeight: 230)
      }

      PeriodPicker(period: $period, presets: ranges, earliest: Calendar.current.date(byAdding: .year, value: -5, to: .now) ?? .now)
    }
    .padding(20)
    .heroCardStyle()
    .padding(.top, 8)
  }

  // MARK: Plan

  private func planSection(for holding: Holding) -> some View {
    let active = holding.activeAlerts.sorted {
      (quote.flatMap($0.distance(for:)) ?? .infinity) < (quote.flatMap($1.distance(for:)) ?? .infinity)
    }
    let fired = (holding.alerts ?? []).filter { !$0.isActive }.sorted { ($0.triggeredAt ?? $0.createdAt) > ($1.triggeredAt ?? $1.createdAt) }
    return VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Your Plan", subtitle: "Everything Dippy watches on \(symbol)") {
        InfoButton(topic: .zones)
      }
      VStack(alignment: .leading, spacing: 0) {
        if active.isEmpty {
          VStack(spacing: 12) {
            LivelyOwl().frame(width: 56, height: 64)
            Text("No plan for \(symbol) yet")
              .font(.headline)
            Text("Pick a buy zone, a sell zone, and as many smart alerts as you like.")
              .font(.subheadline)
              .foregroundStyle(Palette.secondaryText)
              .multilineTextAlignment(.center)
            Button {
              showsPlanBuilder = true
            } label: {
              Label("Add alerts", systemImage: "plus")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
            }
            .buttonStyle(.dipwisePrimary)
          }
          .padding(20)
          .frame(maxWidth: .infinity)
        } else {
          FoldedAlertList(alerts: active, quote: quote, delete: deleteAlert) { alert in
            Button {
              showsPlanBuilder = true
            } label: {
              PlanRow(alert: alert, quote: quote, showsOdds: subscription.isPro || alert.id == active.first?.id)
            }
            .buttonStyle(.plain)
            .contextMenu {
              Button("Edit", systemImage: "pencil") { showsPlanBuilder = true }
              Button("Delete", systemImage: "trash", role: .destructive) { deleteAlert(alert) }
            }
          }
          Divider()
        }

        if !active.isEmpty {
          // The same big button as when there's no plan yet: one clear way to change the plan.
          Button {
            showsPlanBuilder = true
          } label: {
            Label("Edit Alerts", systemImage: "pencil")
              .font(.headline)
              .frame(maxWidth: .infinity)
              .padding(.vertical, 4)
          }
          .buttonStyle(.dipwisePrimary)
          .padding(16)
        }

        if !fired.isEmpty {
          Divider()
          DisclosureGroup {
            ForEach(fired) { alert in
              HStack(spacing: 10) {
                Image(systemName: alert.kind.systemImage)
                  .foregroundStyle(alert.kind.side.color)
                  .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                  Text(alert.summary(for: quote))
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                  if let triggeredAt = alert.triggeredAt, let price = alert.triggeredPrice {
                    Text("Fired \(triggeredAt.formatted(.relative(presentation: .named))) at \(format(price))")
                      .font(.caption)
                      .foregroundStyle(Palette.secondaryText)
                  }
                }
                Spacer()
                Button("Alert Me Again") { rearm(alert) }
                  .font(.caption.weight(.semibold))
                  .buttonStyle(.bordered)
                  .controlSize(.small)
              }
              .padding(.vertical, 4)
              .contextMenu {
                Button("Alert Me Again", systemImage: "bell") { rearm(alert) }
              }
            }
          } label: {
            Label("Alert History", systemImage: "clock.arrow.circlepath")
              .font(.subheadline.weight(.semibold))
          }
          .padding(16)
        }
      }
      .cardStyle()
    }
  }

  // MARK: Stats

  private func keyStats(_ quote: Quote) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Key Numbers")
      TileGrid {
        StatTile(title: "52-week range", value: "\(format(quote.low52)) – \(format(quote.high52))", systemImage: "arrow.left.and.right", tint: Palette.green)
        StatTile(title: "From 52-week high", value: quote.drawdownFromHigh.formatted(.percent.precision(.fractionLength(1))), systemImage: "chart.line.downtrend.xyaxis", tint: quote.drawdownFromHigh < -0.1 ? Palette.loss : Palette.green)
        if let average = quote.movingAverage(days: 200) {
          StatTile(title: "vs 200-day average", value: (quote.price / average - 1).formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())), systemImage: "waveform.path.ecg", tint: quote.price >= average ? Palette.green : Palette.loss)
        }
        if let average = quote.movingAverage(days: 50) {
          StatTile(title: "vs 50-day average", value: (quote.price / average - 1).formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())), systemImage: "waveform.path", tint: quote.price >= average ? Palette.green : Palette.loss)
        }
      }
    }
  }

  private func positionSection(for holding: Holding) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Your Position") {
        Button("Edit") { showsPositionEditor = true }
          .font(.subheadline.weight(.semibold))
      }
      VStack(spacing: 0) {
        DetailRow(title: "Shares", value: holding.shares.formatted())
        Divider().padding(.leading, 16)
        DetailRow(title: "Market value", value: quote.map { format(holding.value(at: $0.price)) } ?? "—")
        if holding.averageCost > 0 {
          Divider().padding(.leading, 16)
          DetailRow(title: "Average cost", value: format(holding.averageCost))
          if let quote, let gain = holding.gain(at: quote.price) {
            Divider().padding(.leading, 16)
            HStack {
              Text("Total return")
              Spacer()
              Text(format(holding.value(at: quote.price) - holding.costBasis))
                .lineLimit(1)
                .dipwiseScale(0.5)
                .monospacedDigit()
                .foregroundStyle(.primary)
              ChangeBadge(change: gain)
            }
            .padding(16)
          }
        }
      }
      .cardStyle()
    }
  }

  private func dividendSection(_ quote: Quote, holding: Holding) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Dividends")
      VStack(spacing: 0) {
        DetailRow(title: "Last 12 months", value: format(quote.trailingAnnualDividend) + " / share")
        Divider().padding(.leading, 16)
        DetailRow(title: "Yield", value: quote.dividendYield.formatted(.percent.precision(.fractionLength(2))))
        if holding.isOwned {
          Divider().padding(.leading, 16)
          DetailRow(title: "Your yearly income", value: format(quote.trailingAnnualDividend * holding.shares))
        }
        if let next = quote.projectedDividends.first {
          Divider().padding(.leading, 16)
          DetailRow(title: "Next expected", value: "\(next.date.formatted(.dateTime.day().month(.abbreviated))) · \(format(next.amount))")
        }
      }
      .cardStyle()
    }
  }

  // MARK: Actions

  /// Turns a fired alert back on, if the free plan still has room.
  private func rearm(_ alert: PriceAlert) {
    guard AlertLimits.canAddAlert(in: modelContext, isPro: subscription.isPro) else {
      showsPaywall = true
      return
    }
    alert.rearm(currentPrice: quote?.price ?? alert.priceAtCreation)
    try? modelContext.save()
    SnapshotPublisher.publish(context: modelContext)
  }

  private func deleteAlert(_ alert: PriceAlert) {
    Task { await flock.withdraw(alert) }
    withAnimation(.smooth) { modelContext.delete(alert) }
    try? modelContext.save()
    SnapshotPublisher.publish(context: modelContext)
  }

  private func remove(_ holding: Holding) {
    let alerts = holding.alerts ?? []
    Task {
      for alert in alerts { await flock.withdraw(alert) }
    }
    modelContext.delete(holding)
    try? modelContext.save()
    SnapshotPublisher.publish(context: modelContext)
    dismiss()
  }
}

struct DetailRow: View {
  var title: LocalizedStringKey
  var value: String

  var body: some View {
    HStack {
      Text(title)
      Spacer(minLength: 12)
      Text(value)
        .monospacedDigit()
        .foregroundStyle(.primary)
        .multilineTextAlignment(.trailing)
        .lineLimit(1)
        .dipwiseScale(0.5)
    }
    .padding(16)
    .accessibilityElement(children: .combine)
  }
}

/// One alert in a stock's plan: what it watches, how far away it is, and its odds.
private struct PlanRow: View {
  var alert: PriceAlert
  var quote: Quote?
  var showsOdds: Bool

  var body: some View {
    let tint = alert.kind.side.color
    let distance = quote.flatMap { alert.distance(for: $0) }
    let odds = quote.flatMap { AlertOdds(rule: alert.rule, quote: $0) }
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
        HStack(spacing: 6) {
          if let odds, showsOdds, distance != 0 {
            Label(odds.headline, systemImage: "dice")
              .foregroundStyle(Palette.amberText)
          }
          if alert.budget > 0, let quote {
            Text("Budget \(quote.formatted(alert.budget))")
              .foregroundStyle(Palette.secondaryText)
          }
          if alert.repeats {
            Image(systemName: "repeat").foregroundStyle(Palette.secondaryText)
          }
        }
        .font(.caption)
      }
      Spacer(minLength: 6)
      VStack(alignment: .trailing, spacing: 2) {
        Text(distance == 0 ? "Now" : distance.map { $0.formatted(.percent.precision(.fractionLength(1))) } ?? "—")
          .font(.subheadline.bold().monospacedDigit())
          .lineLimit(1)
          .dipwiseScale(0.5)
          .foregroundStyle(distance == 0 || (distance ?? 1) < 0.035 ? tint : .primary)
        Text(distance == 0 ? "active" : "away")
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
      }
      DisclosureChevron()
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .contentShape(.rect)
    .accessibilityElement(children: .combine)
  }
}
