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
  @State private var period: ChartPeriod = .preset(.day)
  @State private var fiveYearQuote: Quote?
  @State private var selectedIndex: Int?
  @State private var showsPositionEditor = false
  @State private var showsRemoveConfirmation = false
  @State private var showsPlanBuilder = Router.startSheet == "plan"
  @State private var showsPaywall = false
  @State private var journalAlert: PriceAlert?
  /// The big price grows with Dynamic Type, like the portfolio value on Home.
  @ScaledMetric(relativeTo: .largeTitle) private var priceSize = 40.0

  init(symbol: String) {
    self.symbol = symbol
    _matches = Query(filter: #Predicate<Holding> { $0.symbol == symbol })
    // Only US stocks and ETFs have a day of 5-minute prices; everything else opens on its week.
    _period = State(initialValue: .preset(MarketData.hasIntradayChart(symbol) ? .day : .week))
  }

  private var ranges: [ChartRange] {
    MarketData.hasIntradayChart(symbol) ? ChartRange.allCases : ChartRange.allCases.filter { $0 != .day }
  }

  @State private var isFollowing: Bool?
  private var holding: Holding? { matches.first }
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
        SmoothLoad(isDataReady: quote != nil, placeholder: StockDetailSkeleton()) { content(for: holding) }
      } else {
        ContentUnavailableView("Not Watching \(symbol)", systemImage: "binoculars", description: Text("This stock was removed."))
      }
    }
    .background(Palette.canvas)
    .navigationTitle(symbol)
    .navigationBarTitleDisplayMode(.inline)
    .dipwiseSheet(isPresented: $showsPositionEditor) {
      if let holding { PositionEditorView(holding: holding) }
    }
    .dipwiseSheet(isPresented: $showsPlanBuilder) {
      if let holding { PlanBuilderView(holding: holding) }
    }
    .dipwiseSheet(item: $journalAlert) { alert in JournalSheet(alert: alert, quote: quote) }
    .dipwiseSheet(isPresented: $showsPaywall) { PaywallView() }
    .task(id: period) {
      if period.isIntraday { await quotes.loadIntraday(symbols: [symbol]) }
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

  private func content(for holding: Holding) -> some View {
    ScrollViewReader { proxy in
      ScrollView {
        VStack(alignment: .leading, spacing: 28) {
          WideColumns(spacing: 28) {
            header(for: holding)
            planSection(for: holding).id("plan")
            if let quote {
              // Odds only for zones the price hasn't reached yet.
              let open = { (alert: PriceAlert?) in alert.flatMap { ($0.distance(for: quote) ?? 0) > 0 ? $0.rule : nil } }
              if open(holding.buyZone) != nil || open(holding.sellZone) != nil {
                OddsForecastCard(symbol: symbol, quote: quote, buyZone: open(holding.buyZone), sellZone: open(holding.sellZone), isPro: subscription.isPro)
                  .id("odds")
                followButton(holding: holding, quote: quote)
              }
              DipBacktestCard(symbol: symbol, quote: quote, isPro: subscription.isPro)
            }
          } trailing: {
            if let quote { keyStats(quote) }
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
        try? await Task.sleep(for: .seconds(1.5))
        if arguments.contains("-scrollToOdds") {
          withAnimation(.smooth) { proxy.scrollTo("odds", anchor: UnitPoint(x: 0.5, y: 0.08)) }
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
        Menu("Options", systemImage: "ellipsis") {
          Button("Add Alerts", systemImage: "bell.badge") { showsPlanBuilder = true }
          Button(holding.isOwned ? "Edit Position" : "Add Position", systemImage: "chart.pie") { showsPositionEditor = true }
          Button("Stop Watching", systemImage: "trash", role: .destructive) { showsRemoveConfirmation = true }
        }
      }
    }
    .confirmationDialog("Stop watching \(symbol)?", isPresented: $showsRemoveConfirmation, titleVisibility: .visible) {
      Button("Stop Watching", role: .destructive) { remove(holding) }
    } message: {
      Text("This removes the stock and all of its alerts.")
    }
  }

  // MARK: Header

  private func header(for holding: Holding) -> some View {
    let series = series
    let selection = selectedIndex.flatMap { series.values.indices.contains($0) ? $0 : nil }
    return VStack(alignment: .leading, spacing: 16) {
      VStack(alignment: .leading, spacing: 4) {
        Text(selection.flatMap { series.dates.indices.contains($0) ? (period.isIntraday ? series.dates[$0].formatted(date: .omitted, time: .shortened) : series.dates[$0].formatted(date: .abbreviated, time: .omitted)) : nil } ?? holding.name)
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
          PriceFreshness(symbol: symbol, exchange: quote.exchange)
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
        if let quote, ![holding.buyZone, holding.sellZone].compactMap({ $0 }).isEmpty {
          let report = flock.reports[symbol]
          VStack(alignment: .leading, spacing: 10) {
            ZoneTrack(
              price: quote.price,
              bands: [holding.buyZone, holding.sellZone].compactMap { $0 }.map { ZoneTrack.Band(range: $0.targetPrice...max($0.targetPrice, $0.upperPrice), side: $0.kind.side, isCrowd: false) }
                + [report?.buyZone.map { ZoneTrack.Band(range: $0, side: .buy, isCrowd: true) },
                   report?.sellZone.map { ZoneTrack.Band(range: $0, side: .sell, isCrowd: true) }].compactMap { $0 },
              low: quote.low52,
              high: quote.high52,
              format: format
            )
            ZoneLegend(showsCrowd: report?.buyZone != nil || report?.sellZone != nil)
          }
          .padding(16)
          Divider()
        }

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
          Button {
            showsPlanBuilder = true
          } label: {
            Label("Add alerts", systemImage: "plus.circle.fill")
              .font(.subheadline.weight(.semibold))
              .frame(maxWidth: .infinity, alignment: .leading)
              .padding(16)
              .contentShape(.rect)
          }
          .buttonStyle(.plain)
          .foregroundStyle(.tint)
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
                    .lineLimit(1)
                  if let triggeredAt = alert.triggeredAt, let price = alert.triggeredPrice {
                    Text("Fired \(triggeredAt.formatted(.relative(presentation: .named))) at \(format(price))")
                      .font(.caption)
                      .foregroundStyle(Palette.secondaryText)
                  }
                }
                Spacer()
                Button(alert.journalAction?.title ?? "Log") { journalAlert = alert }
                  .font(.caption.weight(.semibold))
                  .buttonStyle(.bordered)
                  .controlSize(.small)
              }
              .padding(.vertical, 4)
              .contextMenu {
                Button("Re-arm", systemImage: "arrow.clockwise") { rearm(alert) }
              }
            }
          } label: {
            Label("History · \(fired.count) fired", systemImage: "clock.arrow.circlepath")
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
        if let quote {
          TargetTrack(progress: alert.progress(for: quote), isReached: distance == 0, tint: tint)
        }
      }
      Spacer(minLength: 6)
      VStack(alignment: .trailing, spacing: 2) {
        Text(distance == 0 ? "Now" : distance.map { $0.formatted(.percent.precision(.fractionLength(1))) } ?? "—")
          .font(.subheadline.bold().monospacedDigit())
          .lineLimit(1)
          .dipwiseScale(0.5)
          .foregroundStyle(distance == 0 || (distance ?? 1) < 0.035 ? tint : .primary)
        Text(distance == 0 ? "active" : "away")
          .font(.caption2)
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
