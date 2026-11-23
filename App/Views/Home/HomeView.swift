import StoreKit
import SwiftData
import SwiftUI

struct HomeView: View {
  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @Environment(FlockService.self) private var flock
  @Environment(Router.self) private var router
  @Environment(\.modelContext) private var modelContext
  @Environment(ProgressStore.self) private var progress
  @AppStorage(DippyName.key) private var nickname = ""
  @State private var showsProgress = Router.startSheet == "progress"
  @AppStorage(AlertSettings.showsBriefKey) private var showsBrief = true
  @AppStorage(AlertSettings.briefHiddenDayKey) private var briefHiddenDay = ""
  @State private var showsAddStock = Router.startSheet == "add"
  /// Development only: `-show matchup` opens You vs the Market inside Home, for screenshots.
  @State private var showsMatchup = Router.startSheet == "matchup"
  /// Development only: `-show tour` opens a Pro tour, for checking its layout.
  @State private var showsTour = Router.startSheet == "tour"
  @State private var showsAddPosition = false
  @State private var showsImport = false
  @Environment(SubscriptionManager.self) private var subscription
  @State private var showsDesk = false
  /// Desk Mode is made for iPhone Duo standing like a tent on a desk, so it's offered only there.
  @State private var hinge = HingePose(isFoldable: HomeView.forcesFoldable, isInDeskPose: HomeView.forcesFoldable)
  @State private var showsDeskGuide = false
  @Environment(\.horizontalSizeClass) private var widthClass
  @Environment(\.verticalSizeClass) private var heightClass
  @State private var isLandscape = false
  /// The hinge says tent, but the screen hasn't turned yet.
  @State private var pendingDesk = false

  /// Desk Mode is for the outer display turned sideways, which is what standing the Duo up as a tent shows. That's
  /// known from the screen itself, the moment it happens, even if the hinge hasn't reported anything yet.
  private var isReadyForDesk: Bool {
    // Desk Mode is a landscape screen. The hinge can report the tent a moment before the screen turns, so it waits
    // for the screen: opening earlier drew Desk Mode upright on a phone lying on its side.
    if HomeView.forcesFoldable { return true }
    return hinge.isFoldable && isLandscape && (hinge.isInDeskPose || (widthClass == .compact && heightClass == .compact))
  }
  @State private var period: ChartPeriod = HomeView.startPeriod

  /// Development only: `-homePeriod 1mo` opens Home's chart on that range, for screenshots.
  private static var startPeriod: ChartPeriod {
    #if DEBUG
    let arguments = ProcessInfo.processInfo.arguments
    if let index = arguments.firstIndex(of: "-homePeriod"), arguments.indices.contains(index + 1),
       let range = ChartRange(rawValue: arguments[index + 1]) { return .preset(range) }
    #endif
    return .preset(.day)
  }
  @Environment(\.requestReview) private var requestReview

  /// The portfolio and the chart's line, worked out once whenever prices, rates, holdings, alerts or the period
  /// change, not on every redraw: Home redraws often (Dippy waking, the Flock, the market board), and rebuilding the
  /// whole summary each time is what made scrolling and switching tabs stutter.
  @State private var snapshot: HomeSnapshot?

  private var summary: PortfolioSummary {
    snapshot?.summary ?? freshSummary()
  }

  private func freshSummary() -> PortfolioSummary {
    PortfolioSummary(holdings: holdings, quotes: quotes.quotes, baseCurrency: quotes.baseCurrency, convert: quotes.toBase, intraday: quotes.intraday)
  }

  private var snapshotKey: HomeSnapshot.Key {
    var stamp = holdings.count
    for holding in holdings {
      stamp = stamp &* 31 &+ Int(holding.shares * 1000) &+ (holding.alerts?.count ?? 0) &* 7
      for alert in holding.alerts ?? [] where alert.isActive { stamp = stamp &+ 1 }
    }
    return HomeSnapshot.Key(updated: quotes.lastUpdated, intraday: quotes.intraday.values.reduce(0) { $0 + $1.values.count },
                            currency: quotes.baseCurrency, rates: quotes.rates.count, period: period, holdings: stamp)
  }

  @ViewBuilder
  private var briefBanner: some View {
    if showsBrief && !progress.isBriefDoneToday && briefHiddenDay != Self.today {
      BriefBanner(streak: progress.streak) {
        router.showsBrief = true
      } dismissForToday: {
        withAnimation(.smooth) { briefHiddenDay = Self.today }
      } turnOff: {
        withAnimation(.smooth) { showsBrief = false }
        Task { await NotificationManager.scheduleBriefReminders(streak: 0, skipToday: true) }
      }
      .transition(.opacity)
    }
  }

  var body: some View {
    @Bindable var router = router
    NavigationStack(path: $router.homePath) {
      ScrollView {
        VStack(alignment: .leading, spacing: 32) {
          if holdings.isEmpty {
            FirstPositionCard(
              greeting: greeting,
              stats: [],
              title: "Your owl is ready to watch",
              message: "Add the stocks you own or want to buy. Dippy alerts you when they reach your price.",
              buttonTitle: "Add Your First Stock"
            ) {
              showsAddStock = true
            } importPortfolio: {
              showsImport = true
            }
          } else {
            // Your money first, then what needs a decision, then the daily habit: the order people look in.
            WideColumns(spacing: 32) {
              hero
              firedAlerts
              briefBanner
              MatchupSummaryCard()
              dipRadar
            } trailing: {
              nearTargets
              // Never while an alert waits for a decision: Pro can wait, the alert can't.
              if Self.unansweredFired(in: holdings).isEmpty { ProNudgeCard() }
              MarketBoard(heldSymbols: Set(holdings.map(\.symbol))) { router.selectedTab = .flock }
              flockPulse
              flockMood
            }
          }
          DisclaimerFooter(lastUpdated: quotes.lastUpdated)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 32)
        .dipwiseContentWidth()
      }
      .background(Palette.canvas)
      .navigationTitle("Owlfolio")
      .refreshable { await MarketMonitor.refresh(context: modelContext, quotes: quotes, flock: flock) }
      .toolbar {
        if showsBrief {
          ToolbarItem(placement: .dipwiseLeading) {
            Button {
              showsProgress = true
            } label: {
              StreakChip(streak: progress.streak, isDoneToday: progress.isBriefDoneToday)
            }
          }
        }
        ToolbarItemGroup(placement: .dipwiseTrailing) {
          if hinge.isFoldable {
            // Standing partly open, Desk Mode starts; otherwise the guide shows how to stand the phone.
            Button("Desk Mode", systemImage: "chart.xyaxis.line") {
              if isReadyForDesk { showsDesk = true } else { showsDeskGuide = true }
            }
          }
          Button("Add Stock", systemImage: "plus") { showsAddStock = true }
        }
      }
      .dipwiseSheet(isPresented: $showsProgress) { ProgressHubView() }
      // "What did you do?" from Home's card or straight from the alert's notification.
      .dipwiseSheet(item: Bindable(router).journal) { request in
        if let alert = Self.alert(request.alertID, in: holdings) {
          JournalSheet(alert: alert, quote: quotes[alert.symbol], initialAction: request.action)
        }
      }
      .dipwiseCover(isPresented: $showsDesk) { DeskModeView() }
      .dipwiseSheet(isPresented: $showsDeskGuide) { DeskPoseGuide() }
      .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height } action: { landscape in
        isLandscape = landscape
        if isReadyForDesk && (showsDeskGuide || pendingDesk) {
          showsDeskGuide = false
          pendingDesk = false
          showsDesk = true
        } else if !landscape && showsDesk && !HomeView.forcesFoldable {
          // Turned upright: Desk Mode never shows sideways.
          showsDesk = false
        }
      }
      .onHingePoseChange { pose in
        hinge = HomeView.forcesFoldable ? HingePose(isFoldable: true, isInDeskPose: true) : pose
        if pose.isInDeskPose && showsDeskGuide {
          // Stood up while the guide was open: straight into Desk Mode once the screen has turned to landscape.
          if isReadyForDesk {
            showsDeskGuide = false
            showsDesk = true
          } else {
            pendingDesk = true
          }
        } else if pose.isFoldable && !isReadyForDesk {
          // Folded shut in portrait or opened flat, Desk Mode has nothing to stand on.
          showsDesk = false
        }
      }
      .dipwiseCover(isPresented: $router.showsBrief) { DailyBriefView() }
      .navigationDestination(isPresented: $showsMatchup) { MarketMatchupView() }
      .navigationDestination(for: String.self) { symbol in
        StockDetailView(symbol: symbol)
      }
      .dipwiseHomeScreens()
      .dipwiseSheet(isPresented: $showsAddStock) {
        AddStockView { symbol in
          router.homePath = NavigationPath([symbol])
        }
      }
      .dipwiseSheet(isPresented: $showsImport) { ImportPortfolioView() }
      .dipwiseSheet(isPresented: $showsTour) { ProFeatureTour(feature: .odds) }

      .dipwiseSheet(isPresented: $showsAddPosition) {
        AddPositionSheet {
          // After this sheet has gone, or the Mac drops the next one.
          Task {
            try? await Task.sleep(for: .seconds(0.5))
            showsAddStock = true
          }
        }
      }
      .onChange(of: router.addStockRequests) { showsAddStock = true }
      .task {
        await flock.loadOverview()
        if flock.sentiment == nil { await flock.loadSentiment() }
      }
      #if DEBUG
      .task {
        if Router.startSheet == "income" { router.show(.income) }
      }
      #endif
      .task(id: period) {
        if period.isIntraday { await quotes.loadIntraday(symbols: holdings.map(\.symbol)) }
      }
      .task(id: snapshotKey) {
        let key = snapshotKey
        let summary = freshSummary()
        snapshot = HomeSnapshot(key: key, summary: summary, history: HomeSnapshot.line(summary, period: key.period))
      }
    }
  }

  private var greeting: String {
    DayPeriod(date: .now).greeting(name: DippyName.resolve(nickname))
  }

  /// The 1D chart before today's open, or if today's prices haven't loaded: a flat line at today's value, not
  /// yesterday's session and not an empty card.
  static func withFallback(_ history: (values: [Double], dates: [Date]), value: Double, isToday: Bool, awaiting: Bool) -> (values: [Double], dates: [Date]) {
    // While the market is shut, 1D keeps the last session's line, the same day its numbers come from.
    guard isToday, history.values.count < 2, value > 0 else { return history }
    let start = Calendar.current.startOfDay(for: .now)
    return ([value, value], [start, .now])
  }

  private static var today: String { Date.now.formatted(.iso8601.year().month().day()) }

  // MARK: Sections

  @ViewBuilder
  private var hero: some View {
    let summary = summary
    if summary.hasPositions {
      let history = snapshot.flatMap { $0.key.period == period ? $0.history : nil } ?? HomeSnapshot.line(summary, period: period)
      let format: (Double) -> String = { quotes.formatBase($0) }
      // The line under the total follows the chosen period: today's change on 1D, that period's return otherwise.
      let periodReturn = period == .preset(.day) ? nil : history.values.first.flatMap { first in
        first > 0 ? history.values.last.map { $0 / first - 1 } : nil
      }
      HeroCard(
        title: greeting,
        value: format(summary.totalValue),
        change: periodReturn ?? summary.dayChange,
        changeCaption: periodReturn == nil ? (summary.positions.first?.quote.sessionCaption ?? String(localized: "today")) : (period.isCustom ? String(localized: "in period") : String(localized: "over \(period.title)")),
        values: history.values,
        dates: history.dates,
        stats: [
          HeroStat(value: (summary.dayChangeAmount >= 0 ? "+" : "") + format(summary.dayChangeAmount), label: summary.positions.first.map { $0.quote.isShowingLastSession ? $0.quote.sessionCaption.capitalized : "Today" } ?? "Today", systemImage: "sun.max.fill", tint: summary.dayChangeAmount >= 0 ? Palette.gain : Palette.loss),
          HeroStat(value: summary.totalReturn.map { $0.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())) } ?? "—", label: "Total return", systemImage: "chart.line.uptrend.xyaxis", tint: Palette.gain),
          HeroStat(value: format(summary.annualDividendIncome), label: "Dividends / yr", systemImage: "leaf.fill", tint: Palette.amber),
        ],
        format: format,
        period: $period,
        earliest: summary.earliestDate,
        openDetails: { router.show(.portfolio) },
        mood: OwlMood.current(dayChange: summary.dayChange, isAwake: OwlWake.shared.isAwake),
        status: status(for: summary)
      )
      .equatable()
    } else {
      FirstPositionCard(
        greeting: greeting,
        stats: [
          HeroStat(value: "\(holdings.count)", label: "Watching", systemImage: "binoculars.fill", tint: .white),
          HeroStat(value: "\(summary.activeAlerts.count)", label: "Alerts", systemImage: "bell.fill", tint: Palette.buy),
          HeroStat(value: "\(summary.closeAlertCount())", label: "Close", systemImage: "scope", tint: Palette.amber),
        ]
      ) {
        showsAddPosition = true
      } importPortfolio: {
        showsImport = true
      }
    }
  }

  /// What Dippy says under the chart: the market's moment and the user's closest plan or biggest mover.
  private func status(for summary: PortfolioSummary) -> DippyStatus {
    let leader = summary.positions.max { $0.quote.change < $1.quote.change }
      .map { DippyStatus.Mover(symbol: $0.holding.symbol, change: $0.quote.change) }
    let closest = summary.nearestAlerts.first.flatMap { alert in
      quotes[alert.symbol].flatMap { quote in
        alert.distance(for: quote).map { DippyStatus.Plan(symbol: alert.symbol, distance: $0, isSell: alert.kind.side == .sell) }
      }
    }
    return DippyStatus.make(dayChange: summary.dayChange, leader: leader, closest: closest, isAwake: OwlWake.shared.isAwake)
  }

  @ViewBuilder
  private var nearTargets: some View {
    // Only plans still on their way. One the price has already reached shows as reached on its own alert, in Alerts
    // and on the stock, not here as if it were next.
    let alerts = Array(summary.nearestAlerts.filter { alert in
      guard !alert.conditionMet, let quote = quotes[alert.symbol], let distance = alert.distance(for: quote) else { return false }
      return distance > 0
    }.prefix(4))
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Your Plans", subtitle: alerts.isEmpty ? nil : "Closest to triggering first") {
        NavigationLink {
          AlertInsightsView()
        } label: {
          Label("Insights", systemImage: "chart.bar.xaxis")
            .font(.subheadline.weight(.semibold))
        }
      }
      if alerts.isEmpty {
        EmptyHint(systemImage: "scope", text: "Open a stock and add alerts. Dippy will watch them for you.")
      } else {
        ForEach(alerts) { alert in
          NavigationLink(value: alert.symbol) {
            AlertCard(alert: alert, quote: quotes[alert.symbol])
              .dipwiseHoverLift()
          }
          .buttonStyle(.plain)
        }
      }
    }
  }

  @ViewBuilder
  private var dipRadar: some View {
    if !flock.radar.isEmpty {
      VStack(alignment: .leading, spacing: 14) {
        SectionHeader(title: "Dip Radar", subtitle: "In the crowd's buy zone right now") {
          Button("More") { router.selectedTab = .flock }
            .font(.subheadline.weight(.semibold))
        }
        CardShelf {
          ForEach(flock.radar.prefix(6)) { item in
            NavigationLink {
              FlockDetailView(symbol: item.symbol)
            } label: {
              RadarCard(item: item)
                .dipwiseHoverLift()
                .modifier(ShelfCardWidth(width: 220))
            }
            .buttonStyle(.plain)
          }
        }
      }
    }
  }

  /// Alerts that fired in the last week and haven't been answered yet, each with the same two choices as the
  /// notification, so nothing that fired gets lost.
  @ViewBuilder
  private var firedAlerts: some View {
    let fired = Self.unansweredFired(in: holdings)
    if !fired.isEmpty {
      FiredAlertsCard(alerts: Array(fired.prefix(4)), quotes: quotes.quotes) { alert, action in
        if action.needsPrice {
          // Bought or sold: the journal opens on that answer to confirm the price.
          router.journal = JournalRequest(alertID: alert.id, action: action)
        } else {
          withAnimation(.smooth) { AlertActions.log(action, for: alert) }
          progress.record(.journal)
          ToastCenter.shared.show("Logged in your Dip Journal", systemImage: "book.closed.fill")
          askForRatingIfDue()
        }
      } notYet: { alert in
        withAnimation(.smooth) { AlertActions.keepWatching(alert) }
        ToastCenter.shared.show("Dippy will tell you next time", systemImage: "binoculars.fill")
      } turnOff: { alert in
        withAnimation(.smooth) { alert.seenAt = .now }
      } open: { alert in
        router.homePath.append(alert.symbol)
      }
      .transition(.move(edge: .top).combined(with: .opacity))
    }
  }

  /// The one moment to ask for a rating: right after Dippy's alert worked and the user dealt with it.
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

  @ViewBuilder
  private var flockPulse: some View {
    if !flock.overview.trending.isEmpty {
      VStack(alignment: .leading, spacing: 14) {
        SectionHeader(title: "Flock Pulse", subtitle: "Most new alerts this week") { EmptyView() }
        CardShelf(cardWidth: 170) {
          ForEach(flock.overview.trending.prefix(8)) { item in
            TrendingChip(item: item)
          }
        }
      }
    }
  }

  /// How the flock feels about the market this week, from the daily check-ins.
  @ViewBuilder
  private var flockMood: some View {
    if let sentiment = flock.sentiment {
      VStack(alignment: .leading, spacing: 14) {
        SectionHeader(title: "The Flock's Mood", subtitle: "From this week's check-ins")
        Button { router.selectedTab = .flock } label: {
          FlockSentimentCard(sentiment: sentiment, mine: flock.myCheckIn)
        }
        .buttonStyle(.plain)
      }
    }
  }

  private static func alert(_ id: UUID, in holdings: [Holding]) -> PriceAlert? {
    holdings.lazy.flatMap { $0.alerts ?? [] }.first { $0.id == id }
  }

  private static func unansweredFired(in holdings: [Holding]) -> [PriceAlert] {
    let weekAgo = Date.now.addingTimeInterval(-7 * 86_400)
    let all: [PriceAlert] = holdings.flatMap { $0.alerts ?? [] }
    let waiting = all.filter { alert in
      guard alert.seenAt == nil, let triggered = alert.triggeredAt else { return false }
      return triggered > weekAgo
    }
    return waiting.sorted { ($0.triggeredAt ?? .now) > ($1.triggeredAt ?? .now) }
  }
}

// MARK: - Supporting views

struct EmptyHint: View {
  var systemImage: String
  var text: LocalizedStringKey

  var body: some View {
    Label(text, systemImage: systemImage)
      .font(.subheadline)
      .foregroundStyle(Palette.secondaryText)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(18)
      .cardStyle()
  }
}

struct TrendingChip: View {
  var item: TrendingSymbol

  var body: some View {
    NavigationLink {
      FlockDetailView(symbol: item.symbol)
    } label: {
      VStack(alignment: .leading, spacing: 8) {
        // The company's logo next to its ticker, as everywhere else in the Flock.
        HStack(spacing: 8) {
          TickerBadge(symbol: item.symbol, size: 28)
          Text(item.symbol)
            .font(.headline)
            .lineLimit(1)
            .dipwiseScale(0.7)
          Spacer(minLength: 0)
        }
        Text("\(item.alertsThisWeek) alerts this week")
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
        BuySellBar(buyShare: item.buyShare)
      }
      .frame(width: 130, alignment: .leading)
      .padding(14)
      .cardStyle(cornerRadius: 20)
    }
    .buttonStyle(.plain)
  }
}

struct DisclaimerFooter: View {
  var lastUpdated: Date?
  @Environment(SubscriptionManager.self) private var subscription
  @State private var showsPaywall = false

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      if let lastUpdated {
        Text("Prices updated \(lastUpdated, format: .relative(presentation: .named))")
      }
      if !MarketData.offersRealTime {
        Label("US prices update every 15 minutes. Other markets show their latest close.", systemImage: "clock")
          .font(.caption.weight(.semibold))
      } else if !subscription.isPro {
        Button {
          showsPaywall = true
        } label: {
          Label("Prices are 15 minutes delayed. Real-time with Pro.", systemImage: "clock.badge.exclamationmark")
            .font(.caption.weight(.semibold))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.tint)
        .dipwiseSheet(isPresented: $showsPaywall) { PaywallView() }
      }
      Text("Market data may be delayed. Owlfolio is not a broker and doesn't give investment advice.")
    }
    .font(.caption)
    .foregroundStyle(Palette.secondaryText)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

extension HomeView {
  /// Development only: `-foldable` shows Desk Mode on any iPhone, for testing without iPhone Duo.
  static var forcesFoldable: Bool {
    #if DEBUG
    ProcessInfo.processInfo.arguments.contains("-foldable")
    #else
    false
    #endif
  }
}

extension View {
  /// Portfolio, profile and income, reachable from any tab's stack, so a link to them never lands on a missing screen.
  func dipwiseHomeScreens() -> some View {
    navigationDestination(for: StockRoute.self) { StockDetailView(symbol: $0.symbol) }
    .navigationDestination(for: HomeScreen.self) { screen in
      switch screen {
      case .portfolio: PortfolioView()
      case .profile: InvestorProfileView()
      case .income: IncomePlannerView()
      }
    }
  }
}

/// A fixed card width in a sideways shelf; in the Mac's grid the card fills its column.
private struct ShelfCardWidth: ViewModifier {
  var width: CGFloat

  func body(content: Content) -> some View {
    #if os(macOS)
    content.frame(maxWidth: .infinity)
    #else
    content.frame(width: width)
    #endif
  }
}

/// A stock's own page, reachable from any tab, including the Flock, where a plain ticker opens the crowd report.
struct StockRoute: Hashable {
  var symbol: String
}

extension View {
  /// Makes a stock's logo and name open its page, wherever they appear on their own.
  func opensStock(_ symbol: String) -> some View {
    NavigationLink(value: StockRoute(symbol: symbol)) {
      self.contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityHint("Opens the stock")
  }
}
