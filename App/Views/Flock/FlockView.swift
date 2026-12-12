import SwiftData
import SwiftUI

/// The community hub: what the Dipwise flock is buying, selling, and watching.
struct FlockView: View {
  private enum Board: String, CaseIterable, Identifiable {
    case radar = "Crowd Picks"
    case trending = "Most Alerts"
    case live = "Live"
    var id: Self { self }
  }

  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(FlockService.self) private var flock
  @Environment(QuoteStore.self) private var quotes
  @Environment(SubscriptionManager.self) private var subscription
  @State private var board: Board = .radar
  @State private var query = ""
  @State private var results: [SymbolMatch] = []
  @State private var showsPaywall = false
  /// The locked feature whose explainer is showing.
  @State private var tour: LockedFeature?
  @State private var showsFullFeed = false
  @AppStorage(AlertSettings.shareWithFlockKey) private var sharesPortfolio = false
  @Environment(\.modelContext) private var modelContext

  #if DEBUG
  @State private var scrollPosition = ScrollPosition(idType: String.self)
  #endif

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 28) {
          if !query.isEmpty {
            searchResults
          } else if !flock.isAvailable {
            ContentUnavailableView("The Flock Is Gathering", systemImage: "person.3", description: Text("Anonymous statistics from other Owlfolio investors will appear here soon."))
          } else {
            hero
            if let sentiment = flock.sentiment {
              FlockSentimentCard(sentiment: sentiment, mine: flock.myCheckIn)
                .id("sentiment")
            }
            topInvestors
            owned
            buyingAndSelling
            // Asked once in the intro. Only people who never got that question see the invitation here.
            if !sharesPortfolio && UserDefaults.standard.object(forKey: AlertSettings.shareWithFlockKey) == nil {
              SharePortfolioCard {
                sharesPortfolio = true
                Task { await MarketMonitor.refresh(context: modelContext, quotes: quotes, flock: flock) }
              }
            }
            boards
            yourStocks
            if flock.overview.isSample {
              Label("Sample data shown until Flock sync is connected.", systemImage: "info.circle")
                .font(.caption)
                .foregroundStyle(Palette.secondaryText)
            }
          }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 32)
        #if DEBUG
        // Development only: `-scrollToSentiment` brings the Fear & Greed card to the top, for screenshots.
        .task(id: flock.sentiment != nil) {
          guard flock.sentiment != nil, ProcessInfo.processInfo.arguments.contains("-scrollToSentiment") else { return }
          try? await Task.sleep(for: .seconds(1.5))
          withAnimation(.smooth) { scrollPosition.scrollTo(id: "sentiment", anchor: .top) }
        }
        #endif
        .dipwiseReadableColumn()
        .frame(maxWidth: .infinity)
        .dipwiseNoSideScroll()
      }
      #if DEBUG
      .scrollPosition($scrollPosition)
      #endif
      .background(Palette.canvas)
      .navigationTitle("Flock")
      .toolbar {
        if flock.isAvailable {
          ToolbarItem(placement: .dipwiseTrailing) {
            NavigationLink(value: HomeScreen.profile) {
              Label("Your Profile", systemImage: "person.crop.circle")
            }
          }
        }
      }
      .searchable(text: $query, prompt: "Crowd report for any stock")
      .task(id: query) { await search() }
      .task { await flock.loadOverview() }
      // With no stocks of one's own, or if the first load came back empty, the boards load again: they're about the
      // whole flock, not about what this person owns.
      .task(id: holdings.count) {
        if flock.overview.trending.isEmpty || flock.radar.isEmpty { await flock.loadOverview(force: true) }
      }
      .task { await flock.loadSentiment() }
      .refreshable { await flock.loadOverview(force: true) }
      .dipwiseHomeScreens()
      .dipwiseSheet(isPresented: $showsPaywall) { PaywallView() }
    .dipwiseSheet(item: $tour) { ProFeatureTour(feature: $0) }
    }
  }

  // MARK: Hero

  /// The flock at a glance on the app's navy: a row of anonymous owls, how many set alerts this week, the mood,
  /// and the stocks trading inside the crowd's buy zone right now.
  private var hero: some View {
    let overview = flock.overview
    let faces = Array(flock.leaders.prefix(6))
    let bullish = overview.mood.bullShare >= 0.5
    return VStack(alignment: .leading, spacing: 18) {
      HStack {
        Label("Everyone here is anonymous", systemImage: "lock.fill")
          .font(.caption.weight(.bold))
          .foregroundStyle(Brand.mint)
          .padding(.horizontal, 10)
          .padding(.vertical, 5)
          .background(Brand.mint.opacity(0.15), in: .capsule)
        Spacer()
        InfoButton(topic: .flock)
      }
      HStack(alignment: .center, spacing: 12) {
        VStack(alignment: .leading, spacing: 4) {
          Text("\(overview.investors.formatted()) investors")
            .font(.system(.title, design: .rounded).bold())
            .lineLimit(1)
            .dipwiseScale(0.5)
          Text("set \(overview.alertsThisWeek.formatted()) alerts this week")
            .font(.headline)
            .foregroundStyle(Brand.mint)
        }
        Spacer(minLength: 0)
        LivelyOwl()
          .frame(width: 58, height: 67)
      }
      if !faces.isEmpty {
        HStack(spacing: -4) {
          ForEach(faces) { investor in
            InvestorAvatar(investor: investor, size: 38)
          }
          Text("+\(max(0, overview.investors - faces.count).formatted())")
            .font(.caption.weight(.bold).monospacedDigit())
            .padding(.horizontal, 10)
            .frame(height: 38)
            .background(.white.opacity(0.14), in: .capsule)
            .padding(.leading, 18)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(overview.investors) anonymous investors")
      }
      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text("Market mood")
            .font(.subheadline.weight(.semibold))
          Spacer()
          Text(bullish ? "Optimistic" : "Cautious")
            .font(.subheadline.weight(.bold))
            .foregroundStyle(bullish ? Palette.buy : Palette.sell)
        }
        GeometryReader { geometry in
          HStack(spacing: 3) {
            Capsule().fill(Palette.buy).frame(width: max(6, (geometry.size.width - 3) * overview.mood.bullShare))
            Capsule().fill(Palette.sell)
          }
        }
        .frame(height: 10)
        Text("\(overview.mood.bullShare.formatted(.percent.precision(.fractionLength(0)))) expect stocks they vote on to rise over the next 30 days")
          .font(.caption)
          .foregroundStyle(.white.opacity(0.8))
      }
      .accessibilityElement(children: .combine)
      if !flock.radar.isEmpty {
        VStack(alignment: .leading, spacing: 10) {
          Text("In the crowd's buy zone now")
            .font(.subheadline.weight(.semibold))
          // The company's name with its ticker, so nobody has to know what PLTR is.
          VStack(spacing: 8) {
            ForEach(flock.radar.prefix(3)) { item in
              NavigationLink(value: CrowdReport(symbol: item.symbol)) {
                HStack(spacing: 10) {
                  TickerBadge(symbol: item.symbol, size: 32)
                  VStack(alignment: .leading, spacing: 0) {
                    Text(item.name.isEmpty ? (CompanyDirectory.name(for: item.symbol) ?? item.symbol) : item.name.companyShortName)
                      .font(.subheadline.weight(.semibold))
                      .lineLimit(1)
                    Text(item.symbol)
                      .font(.caption)
                      .foregroundStyle(.white.opacity(0.7))
                  }
                  Spacer(minLength: 8)
                  DisclosureChevron()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Palette.buy.opacity(0.18), in: .rect(cornerRadius: 14, style: .continuous))
                .contentShape(.rect)
              }
              .buttonStyle(.plain)
            }
          }
        }
      }
    }
    .padding(20)
    // The same navy card as Home's and the app icon's.
    .heroCardStyle()
    .padding(.top, 8)
  }

  // MARK: Investors and holdings

  @ViewBuilder
  private var topInvestors: some View {
    if !flock.leaders.isEmpty {
      VStack(alignment: .leading, spacing: 12) {
        SectionHeader(title: "Top Investors", subtitle: "The flock's best 12 months, anonymous") {
          if !subscription.isPro { ProBadge() }
        }
        ScrollView(.horizontal) {
          HStack(spacing: 12) {
            ForEach(Array(flock.leaders.prefix(10).enumerated()), id: \.element.id) { index, investor in
              NavigationLink(value: HomeScreen.investor(investor.id)) {
                InvestorCard(investor: investor, rank: index + 1)
              }
              .buttonStyle(.plain)
            }
          }
          .padding(.vertical, 4)
        }
        .scrollIndicators(.never)
        .scrollClipDisabled()
      }
    }
  }

  @ViewBuilder
  private var owned: some View {
    if !flock.ownership.isEmpty {
      VStack(alignment: .leading, spacing: 12) {
        SectionHeader(title: "What the Flock Owns", subtitle: "Share of members holding each stock")
        VStack(spacing: 0) {
          ForEach(Array(flock.ownership.prefix(8).enumerated()), id: \.element.id) { index, stat in
            NavigationLink(value: CrowdReport(symbol: stat.symbol)) {
              OwnershipRow(rank: index + 1, stat: stat)
            }
            .buttonStyle(.plain)
            if index < min(flock.ownership.count, 8) - 1 {
              Divider().padding(.leading, 84)
            }
          }
        }
        .cardStyle()
      }
    }
  }

  @ViewBuilder
  private var buyingAndSelling: some View {
    if !flock.flows.isEmpty {
      VStack(alignment: .leading, spacing: 12) {
        SectionHeader(title: "Buying and Selling", subtitle: "What members added and trimmed this week") {
          if !subscription.isPro { ProBadge() }
        }
        VStack(spacing: 0) {
          ForEach(Array(flock.flows.prefix(6).enumerated()), id: \.element.id) { index, stat in
            NavigationLink(value: CrowdReport(symbol: stat.symbol)) {
              FlowRow(stat: stat)
            }
            .buttonStyle(.plain)
            .proLocked(!subscription.isPro && index >= 1, message: "See what the flock is buying and selling", feature: .crowd, prompt: index == 1)
            if index < min(flock.flows.count, 6) - 1 {
              Divider().padding(.leading, 62)
            }
          }
        }
        .cardStyle()
      }
    }
  }

  // MARK: Boards

  private var boards: some View {
    VStack(alignment: .leading, spacing: 16) {
      Picker("Board", selection: $board.animation(.smooth)) {
        ForEach(Board.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
      }
      .pickerStyle(.segmented)
      // The Mac shows a picker's title beside it; the segments say it all.
      .labelsHidden()

      switch board {
      case .radar: radar
      case .trending: trending
      case .live: live
      }
    }
  }

  @ViewBuilder
  private var radar: some View {
    HStack {
      Text("Stocks trading inside the range where most investors plan to buy.")
        .font(.subheadline)
        .foregroundStyle(Palette.secondaryText)
      Spacer()
      InfoButton(topic: .radar)
    }
    if flock.radar.isEmpty {
      EmptyHint(systemImage: "scope", text: flock.isLoadingOverview ? "Scanning the flock…" : "No popular stocks are in the crowd's buy zone right now.")
    } else {
      let freeCount = 2
      ForEach(Array(flock.radar.enumerated()), id: \.element.id) { index, item in
        NavigationLink(value: CrowdReport(symbol: item.symbol)) {
          RadarCard(item: item)
        }
        .buttonStyle(.plain)
        .proLocked(!subscription.isPro && index >= freeCount, message: "See every dip the crowd is buying", feature: .crowd, prompt: index == freeCount)
      }
    }
  }

  private var trending: some View {
    VStack(spacing: 0) {
      // What "most" means here, so it's never mistaken for price moves.
      Label("Stocks with the most new alerts this week", systemImage: "bell.badge")
        .font(.subheadline)
        .foregroundStyle(Palette.secondaryText)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
      Divider()
      ForEach(Array(flock.overview.trending.enumerated()), id: \.element.id) { index, item in
        NavigationLink(value: CrowdReport(symbol: item.symbol)) {
          TrendingRow(rank: index + 1, item: item)
        }
        .buttonStyle(.plain)
        if index < flock.overview.trending.count - 1 {
          Divider().padding(.leading, 100)
        }
      }
    }
    .cardStyle()
  }

  private var live: some View {
    let available = Array(flock.overview.feed.prefix(subscription.isPro ? 30 : 5))
    // Five at first, the rest one tap away, so the Flock screen stays short.
    let events = showsFullFeed ? available : Array(available.prefix(5))
    return VStack(alignment: .leading, spacing: 14) {
      ForEach(events) { event in
        NavigationLink(value: CrowdReport(symbol: event.symbol)) {
          FeedRow(event: event)
        }
        .buttonStyle(.plain)
      }
      if available.count > 5 {
        ShowAllButton(isExpanded: $showsFullFeed)
      }
      if !subscription.isPro {
        ProUnlockButton(title: "See the Full Live Feed with Pro", isWide: true) { tour = .live }
      }
    }
    .padding(18)
    .cardStyle()
  }

  // MARK: Your stocks

  @ViewBuilder
  private var yourStocks: some View {
    if !holdings.isEmpty {
      VStack(alignment: .leading, spacing: 14) {
        SectionHeader(title: "Your Stocks", subtitle: "Crowd conviction on what you follow")
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 12)], spacing: 12) {
          ForEach(holdings) { holding in
            NavigationLink(value: CrowdReport(symbol: holding.symbol)) {
              FlockSnapshotCard(symbol: holding.symbol, report: flock.reports[holding.symbol])
            }
            .buttonStyle(.plain)
            .task {
              if let quote = quotes[holding.symbol] { await flock.load(symbol: holding.symbol, currentPrice: quote.price) }
            }
          }
        }
      }
    }
  }

  private var searchResults: some View {
    VStack(spacing: 0) {
      ForEach(results) { match in
        NavigationLink(value: CrowdReport(symbol: match.symbol)) {
          HStack(spacing: 12) {
            TickerBadge(symbol: match.symbol, size: 38)
            VStack(alignment: .leading, spacing: 2) {
              Text(match.symbol).font(.headline)
              Text(match.name.companyShortName).font(.subheadline).foregroundStyle(Palette.secondaryText).lineLimit(1)
            }
            Spacer()
            DisclosureChevron()
          }
          .padding(14)
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
        Divider().padding(.leading, 64)
      }
    }
    .cardStyle()
    .padding(.top, 8)
  }

  private func search() async {
    let text = query.trimmingCharacters(in: .whitespaces)
    guard !text.isEmpty else { results = []; return }
    try? await Task.sleep(for: .milliseconds(300))
    guard !Task.isCancelled else { return }
    results = (try? await QuoteService().search(text)) ?? []
  }
}

private struct TrendingRow: View {
  var rank: Int
  var item: TrendingSymbol

  var body: some View {
    HStack(spacing: 14) {
      Text("\(rank)")
        .font(.headline.monospacedDigit())
        .foregroundStyle(Palette.secondaryText)
        .frame(width: 22)
      TickerBadge(symbol: item.symbol, size: 36)
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 6) {
          Text(item.symbol).font(.headline)
          Spacer()
          Text("\(item.alertsThisWeek)")
            .font(.subheadline.weight(.semibold).monospacedDigit())
          Text(item.weekChange, format: .percent.precision(.fractionLength(0)).sign(strategy: .always()))
            .font(.caption.weight(.semibold).monospacedDigit())
            .foregroundStyle(item.weekChange >= 0 ? Palette.green : Palette.loss)
        }
        HStack(spacing: 8) {
          BuySellBar(buyShare: item.buyShare)
          Text("\(item.buyShare, format: .percent.precision(.fractionLength(0))) buy")
            .font(.caption.weight(.semibold))
            .foregroundStyle(Palette.buy)
            .frame(width: 64, alignment: .trailing)
        }
      }
      DisclosureChevron()
    }
    .padding(16)
    .contentShape(.rect)
    .accessibilityElement(children: .combine)
  }
}

private struct FlockSnapshotCard: View {
  var symbol: String
  var report: FlockReport?

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        TickerBadge(symbol: symbol, size: 34)
        Spacer()
        if let report {
          ConvictionGauge(score: report.conviction, diameter: 38)
        }
      }
      Text(symbol)
        .font(.headline)
      if let report, report.hasEnoughData {
        Text(report.convictionLabel)
          .font(.caption.weight(.semibold))
          .foregroundStyle(Palette.buy)
        BuySellBar(buyShare: report.buyShare)
        Text("\(report.watcherCount) investors")
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
      } else {
        Text(report == nil ? "Loading…" : "Not enough data yet")
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
      }
    }
    .padding(16)
    .frame(maxWidth: .infinity, alignment: .leading)
    .cardStyle(cornerRadius: 20)
    .accessibilityElement(children: .combine)
  }
}

/// A stock's crowd report, pushed in the Flock tab. Distinct from the plain symbol other tabs push for a stock's page.
struct CrowdReport: Hashable {
  var symbol: String
}
