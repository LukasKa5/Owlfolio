import SwiftData
import SwiftUI

/// The full crowd report for any stock, built only from anonymous alert data.
struct FlockDetailView: View {
  var symbol: String

  @Query private var matches: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @Environment(FlockService.self) private var flock
  @Environment(SubscriptionManager.self) private var subscription
  @Environment(\.modelContext) private var modelContext
  @Environment(ProgressStore.self) private var progress
  @State private var showsAllRelated = false
  @State private var quote: Quote?
  @State private var showsAddStock = false
  @State private var showsPaywall = false
  /// The locked feature whose explainer is showing.
  @State private var tour: LockedFeature?
  @State private var suggestion: PlanRequest?

  init(symbol: String) {
    self.symbol = symbol
    _matches = Query(filter: #Predicate<Holding> { $0.symbol == symbol })
  }

  private var holding: Holding? { matches.first }
  private var report: FlockReport? { flock.reports[symbol] }
  private var isPro: Bool { subscription.isPro }
  /// Free members see the crowd zone in full for stocks they already follow.
  private var zoneUnlocked: Bool { isPro || holding != nil }
  private func format(_ value: Double) -> String { quote?.formatted(value) ?? value.formatted(.number.precision(.fractionLength(2))) }

  var body: some View {
    SmoothLoad(placeholder: FlockDetailSkeleton()) {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        header
        if !flock.isAvailable {
          EmptyHint(systemImage: "person.3", text: "Crowd statistics are coming soon.")
        } else if let report {
          ownershipSection
          if let quote, let dips = flock.dipBehavior(for: quote), dips.dips > 0 {
            dipSection(dips)
          }
          leadersSection
          if report.hasEnoughData {
            conviction(report)
            VoteCard(symbol: symbol, votes: report.votes, userVote: flock.userVote(for: symbol)) { bullish in
              let isFirst = flock.userVote(for: symbol) == nil
              Task { await flock.vote(symbol: symbol, bullish: bullish) }
              if isFirst { progress.record(.vote) }
            }
            crowdZone(report)
            momentum(report).id("momentum")
            trackRecord(report)
            mix(report)
            feed(report)
            related(report)
            if report.isSample {
              Label("Sample data shown until Flock sync is connected.", systemImage: "info.circle")
                .font(.caption)
                .foregroundStyle(Palette.secondaryText)
            }
          } else {
            EmptyHint(systemImage: "person.3", text: "Not enough investors are watching \(symbol) yet. Your alerts help build the flock.")
          }
        } else {
          FlockLoadingState(minHeight: 200) {
            if let quote { await flock.load(symbol: symbol, currentPrice: quote.price) }
          }
        }
      }
      .padding(.horizontal, 20)
      .padding(.bottom, 32)
      .dipwiseReadableColumn()
      .frame(maxWidth: .infinity)
      .dipwiseNoSideScroll()
    }
    #if DEBUG
    // Development only: `-scrollToMomentum` brings the Momentum card to the top, for checking it.
    .defaultScrollAnchor(ProcessInfo.processInfo.arguments.contains("-scrollToMomentum") ? .center : nil)
    #endif
    }
    .background(Palette.canvas)
    .navigationTitle("Crowd Report")
    .navigationBarTitleDisplayMode(.inline)
    .dipwiseSheet(isPresented: $showsAddStock) {
      NavigationStack {
        Group {
        StockSetupView(match: SymbolMatch(symbol: symbol, name: quote?.name ?? symbol, exchange: "", type: "")) { _ in
          showsAddStock = false
        }
        }
        .dipwiseSheetBars()
      }
    }
    .dipwiseSheet(isPresented: $showsPaywall) { PaywallView() }
    .dipwiseSheet(item: $tour) { ProFeatureTour(feature: $0) }
    .dipwiseSheet(item: $suggestion) { request in
      PlanBuilderView(holding: request.holding, suggestion: request.suggestion)
    }
    .task {
      quote = quotes[symbol]
      if quote == nil, let fresh = try? await QuoteService().quote(for: symbol) {
        quote = fresh
      }
      if let quote { await flock.load(symbol: symbol, currentPrice: quote.price) }
    }
  }

  // MARK: Header

  private var stockIdentity: some View {
    HStack(spacing: 14) {
      TickerBadge(symbol: symbol, size: 50)
      VStack(alignment: .leading, spacing: 2) {
        // The name wraps instead of being cut short, and the price and its change share one size, never shrunk.
        Text(quote?.name ?? symbol)
          .font(.headline)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
        if let quote {
          ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { priceAndChange(quote) }
            VStack(alignment: .leading, spacing: 2) { priceAndChange(quote) }
          }
        }
      }
      .layoutPriority(1)
    }
  }

  @ViewBuilder
  private func priceAndChange(_ quote: Quote) -> some View {
    Text(quote.formatted(quote.price))
      .font(.subheadline.weight(.semibold).monospacedDigit())
      .lineLimit(1)
      .fixedSize()
    ChangeBadge(change: quote.change)
  }

  /// The stock itself, at the top, with no buttons: the whole row always opens the stock's page, from wherever the
  /// report was opened, whether or not it's on the watchlist.
  private var header: some View {
    // A value link into the stack's own stock route, like every other stock row in the app, so it never fights the
    // stack's path (pushing by a flag there froze the screen). The stock is added first if it isn't watched yet.
    NavigationLink(value: StockRoute(symbol: symbol)) {
      HStack(spacing: 14) {
        stockIdentity
        Spacer(minLength: 8)
        DisclosureChevron()
      }
      .contentShape(.rect)
      .padding(.top, 8)
    }
    .buttonStyle(.plain)
    .simultaneousGesture(TapGesture().onEnded(prepareStock))
    .accessibilityHint("Opens the stock")
  }

  /// Hands the stock's page the price already loaded here. Opening a stock never adds it to the watchlist; its page
  /// offers that itself.
  private func prepareStock() {
    if let quote = quote ?? quotes[symbol] { quotes.store(quote) }
  }

  // MARK: Sections

  private func conviction(_ report: FlockReport) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text("Crowd conviction")
          .font(.headline)
        Spacer()
        Label("From real alerts", systemImage: "person.3.fill")
          .font(.caption.weight(.semibold))
          .foregroundStyle(Palette.secondaryText)
        InfoButton(topic: .conviction)
      }
      HStack(spacing: 18) {
        ConvictionGauge(score: report.conviction)
        VStack(alignment: .leading, spacing: 6) {
          Text(report.convictionLabel)
            .font(.title3.bold())
            .foregroundStyle(report.conviction >= 55 ? Palette.buy : (report.conviction < 45 ? Palette.sell : .primary))
          Text(report.convictionBlurb)
            .font(.footnote)
            .foregroundStyle(Palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      HStack(spacing: 12) {
        MiniStat(title: "Investors", value: report.watcherCount.formatted())
        MiniStat(title: "Buy-side", value: report.buyShare.formatted(.percent.precision(.fractionLength(0))))
        MiniStat(title: "Near price", value: "\(report.nearPriceCount)")
      }
    }
    .padding(18)
    .cardStyle()
  }

  private func crowdZone(_ report: FlockReport) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text("Crowd zones")
          .font(.headline)
        Spacer()
        Label("Anonymous", systemImage: "eye.slash.fill")
          .font(.caption.weight(.semibold))
          .foregroundStyle(Palette.secondaryText)
        InfoButton(topic: .crowdZone)
      }
      VStack(alignment: .leading, spacing: 14) {
        Text(report.buyShare >= 0.5 ? "The crowd is hunting a dip" : "The crowd is taking profit")
          .font(.subheadline.weight(.semibold))
        ZoneTrack(
          price: report.currentPrice,
          bands: [
            report.buyZone.map { ZoneTrack.Band(range: $0, side: .buy, isCrowd: true) },
            report.sellZone.map { ZoneTrack.Band(range: $0, side: .sell, isCrowd: true) },
            holding?.buyZone.map { ZoneTrack.Band(range: $0.targetPrice...max($0.targetPrice, $0.upperPrice), side: .buy, isCrowd: false) },
            holding?.sellZone.map { ZoneTrack.Band(range: $0.targetPrice...max($0.targetPrice, $0.upperPrice), side: .sell, isCrowd: false) },
          ].compactMap { $0 },
          low: nil,
          high: nil,
          format: format
        )
        ZoneLegend()
        VStack(spacing: 8) {
          if let zone = report.buyZone {
            zoneRow(title: "Buy zone", zone: zone, count: report.buyLevels.count, color: Palette.buy)
            if let median = report.medianBuy, let average = report.averageBuy {
              statLine(median: median, average: average)
            }
          }
          if let zone = report.sellZone {
            zoneRow(title: "Sell zone", zone: zone, count: report.sellLevels.count, color: Palette.sell)
            if let median = report.medianSell, let average = report.averageSell {
              statLine(median: median, average: average)
            }
          }
        }
        if let zone = report.buyZone {
          Button {
            copyZone(zone, kind: .buyZone)
          } label: {
            // There's only ever one buy zone per stock, so this moves the user's own rather than adding a second alert.
            Label(holding?.buyZone == nil ? "Use the crowd's buy zone" : "Move my buy zone to the crowd's", systemImage: "square.on.square")
              .font(.subheadline.weight(.semibold))
              .frame(maxWidth: .infinity)
              .padding(.vertical, 8)
          }
          .buttonStyle(.bordered)
          .tint(Palette.buy)
        }
      }
      .proLocked(!zoneUnlocked, message: "Watch \(symbol) to unlock its crowd zones for free, or go Pro for every stock", feature: .crowd)
    }
    .padding(18)
    .cardStyle()
  }

  private func statLine(median: Double, average: Double) -> some View {
    HStack {
      Text("Median \(format(median)) · Average \(format(average))")
        .font(.caption.monospacedDigit())
        .foregroundStyle(Palette.secondaryText)
      Spacer()
      InfoButton(topic: .medianAverage)
    }
    .padding(.leading, 16)
  }

  private func zoneRow(title: String, zone: ClosedRange<Double>, count: Int, color: Color) -> some View {
    HStack {
      Circle().fill(color).frame(width: 8, height: 8)
      Text(title).font(.subheadline.weight(.semibold))
      Spacer()
      Text("\(format(zone.lowerBound))–\(format(zone.upperBound))")
        .lineLimit(1)
        .dipwiseScale(0.5)
        .font(.subheadline.monospacedDigit())
      Text("· \(count)")
        .font(.caption)
        .foregroundStyle(Palette.secondaryText)
    }
    .accessibilityElement(children: .combine)
  }

  /// Where investors are waiting to buy and sell, said in two plain sentences, then drawn on one price line: the
  /// range where most buyers wait in green, where most sellers wait in red, today's price, and the person's own zone.
  private func distribution(_ report: FlockReport) -> some View {
    ReportSection(title: "Where investors buy and sell", systemImage: "chart.bar.xaxis", isLocked: !isPro, message: "See the prices investors are waiting for") {
      VStack(alignment: .leading, spacing: 16) {
        let buy = CrowdRange(levels: report.buyLevels, today: report.currentPrice)
        let sell = CrowdRange(levels: report.sellLevels, today: report.currentPrice)
        if let buy {
          crowdLine(title: "Waiting to buy: ^[\(buy.count) investor](inflect: true)",
                    detail: String(localized: "Most between \(format(buy.low)) and \(format(buy.high)), \(buy.distanceText) below today."),
                    systemImage: "arrow.down.to.line", color: Palette.buy)
        }
        if let sell {
          crowdLine(title: "Waiting to sell: ^[\(sell.count) investor](inflect: true)",
                    detail: String(localized: "Most between \(format(sell.low)) and \(format(sell.high)), \(sell.distanceText) above today."),
                    systemImage: "arrow.up.to.line", color: Palette.sell)
        }
        CrowdPriceLine(today: report.currentPrice, buy: buy, sell: sell,
                       mine: holding?.buyZone?.rule.referencePrice, format: format)
      }
    }
  }

  private func crowdLine(title: LocalizedStringKey, detail: String, systemImage: String, color: Color) -> some View {
    HStack(alignment: .top, spacing: 12) {
      Image(systemName: systemImage)
        .font(.headline)
        .foregroundStyle(color)
        .frame(width: 28)
      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .font(.headline)
        Text(detail)
          .font(.subheadline)
          .foregroundStyle(Palette.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .accessibilityElement(children: .combine)
  }

  private func momentum(_ report: FlockReport) -> some View {
    ReportSection(title: "Momentum", systemImage: "flame.fill", isLocked: !isPro, message: "Track how fast interest is growing") {
      VStack(alignment: .leading, spacing: 14) {
        HStack(spacing: 12) {
          MiniStat(title: "This week", value: "\(report.alertsThisWeek)")
          MiniStat(title: "vs last week", value: report.weekChange.formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always())),
                   color: report.weekChange >= 0 ? Palette.green : Palette.loss)
          MiniStat(title: "Fired 24h", value: "\(report.triggeredLast24h)")
        }
        ActivityBars(counts: report.weeklyActivity)
          .frame(height: 96)
        Text("New alerts per week")
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
      }
    }
  }

  @ViewBuilder
  private func trackRecord(_ report: FlockReport) -> some View {
    if let record = report.trackRecord {
      ReportSection(title: "Did buying the dip work?", systemImage: "checkmark.seal.fill", isLocked: !isPro, message: "See how the crowd's buy alerts have performed") {
        VStack(alignment: .leading, spacing: 12) {
          HStack(spacing: 12) {
            MiniStat(title: "Avg. since fired", value: record.averageReturn.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())),
                     color: record.averageReturn >= 0 ? Palette.green : Palette.loss)
            MiniStat(title: "In profit", value: record.winRate.formatted(.percent.precision(.fractionLength(0))))
            MiniStat(title: "Alerts fired", value: "\(record.count)")
          }
          Text("Based on buy alerts that fired in the last 6 months, compared with today's price. Past results don't predict the future.")
            .font(.caption)
            .foregroundStyle(Palette.secondaryText)
        }
      }
    }
  }

  private func mix(_ report: FlockReport) -> some View {
    let maxCount = report.mix.map(\.count).max() ?? 1
    return ReportSection(title: "Alert mix", systemImage: "sparkles", isLocked: !isPro, message: "See which alerts investors rely on") {
      VStack(spacing: 10) {
        ForEach(report.mix, id: \.kind) { item in
          HStack(spacing: 10) {
            Image(systemName: item.kind.systemImage)
              .foregroundStyle(item.kind.side.color)
              .frame(width: 20)
            Text(item.kind.title)
              .font(.subheadline)
              .frame(width: 120, alignment: .leading)
            GeometryReader { geometry in
              Capsule()
                .fill((item.kind.side.color).opacity(0.6))
                .frame(width: max(4, geometry.size.width * Double(item.count) / Double(maxCount)), height: 8)
                .frame(maxHeight: .infinity)
            }
            .frame(height: 16)
            Text("\(item.count)")
              .font(.caption.monospacedDigit())
              .foregroundStyle(Palette.secondaryText)
              .frame(width: 34, alignment: .trailing)
          }
          .accessibilityElement(children: .combine)
        }
      }
    }
  }

  private func feed(_ report: FlockReport) -> some View {
    let events = Array(report.feed.prefix(isPro ? 12 : 3))
    return VStack(alignment: .leading, spacing: 14) {
      Label("Live activity", systemImage: "waveform.path.ecg")
        .font(.headline)
      ForEach(events) { event in
        FeedRow(event: event, showsSymbol: false)
      }
      if !isPro && report.feed.count > events.count {
        ProUnlockButton(title: "See All Activity with Pro", isWide: true) { tour = .live }
      }
    }
    .padding(18)
    .cardStyle()
  }

  @ViewBuilder
  private func related(_ report: FlockReport) -> some View {
    if !report.related.isEmpty {
      let rows = showsAllRelated ? report.related : Array(report.related.prefix(4))
      let widest = report.related.map(\.overlap).max() ?? 1
      VStack(alignment: .leading, spacing: 0) {
        Label("Investors watching \(symbol) also watch", systemImage: "person.2.wave.2.fill")
          .font(.headline)
          .padding([.horizontal, .top], 18)
          .padding(.bottom, 6)
        // One row per stock, like What the Flock Owns: logo, ticker, and how many of the same people watch it.
        ForEach(Array(rows.enumerated()), id: \.element.id) { index, item in
          NavigationLink(value: CrowdReport(symbol: item.symbol)) {
            HStack(spacing: 12) {
              TickerBadge(symbol: item.symbol, size: 32)
              VStack(alignment: .leading, spacing: 5) {
                HStack {
                  Text(item.symbol).font(.subheadline.weight(.bold))
                  Spacer()
                  Text("\(item.overlap, format: .percent.precision(.fractionLength(0))) also watch it")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Palette.secondaryText)
                }
                Capsule().fill(.quaternary)
                  .overlay(alignment: .leading) {
                    Capsule().fill(Palette.green).scaleEffect(x: max(0.04, item.overlap / widest), anchor: .leading)
                  }
                  .frame(height: 5)
              }
              DisclosureChevron()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .contentShape(.rect)
          }
          .buttonStyle(.plain)
          .accessibilityElement(children: .combine)
          if index < rows.count - 1 {
            Divider().padding(.leading, 62)
          }
        }
        if report.related.count > 4 {
          Divider()
          ShowAllButton(isExpanded: $showsAllRelated)
        } else {
          Spacer().frame(height: 8)
        }
      }
      .cardStyle()
    }
  }

  // MARK: Holdings and moves

  @ViewBuilder
  private var ownershipSection: some View {
    if let stat = flock.ownership(of: symbol) {
      let flow = flock.flow(of: symbol)
      ReportSection(title: "Who Owns It", systemImage: "chart.pie.fill", isLocked: false, message: "") {
        VStack(alignment: .leading, spacing: 12) {
          HStack(spacing: 10) {
            MiniStat(title: "of the flock own it", value: stat.share.formatted(.percent.precision(.fractionLength(0))))
            MiniStat(title: "typical portfolio share", value: stat.averageWeight.formatted(.percent.precision(.fractionLength(0))))
          }
          if let flow {
            VStack(alignment: .leading, spacing: 6) {
              Text("This week")
                .font(.subheadline.weight(.semibold))
              BuySellBar(buyShare: flow.buyShare)
              HStack {
                Text("\(flow.buyers) added").foregroundStyle(Palette.buy)
                Spacer()
                Text("\(flow.sellers) trimmed").foregroundStyle(Palette.sell)
              }
              .font(.caption.weight(.semibold).monospacedDigit())
            }
            .proLocked(!isPro, message: "See who's adding and trimming with Pro", feature: .crowd)
          }
        }
      }
    }
  }

  /// What the flock did the last times this stock dipped, and how those dips played out.
  private func dipSection(_ dips: DipBehavior) -> some View {
    ReportSection(title: "When It Dips", systemImage: "arrow.down.right.circle.fill", isLocked: !isPro,
                  message: "See how the flock handles dips with Pro") {
      VStack(alignment: .leading, spacing: 12) {
        Text("\(symbol) dropped 8% or more from a recent high \(dips.dips) \(dips.dips == 1 ? "time" : "times") in the past year.")
          .font(.subheadline)
          .foregroundStyle(Palette.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 10) {
          MiniStat(title: "bought the dip", value: dips.boughtShare.formatted(.percent.precision(.fractionLength(0))), color: Palette.buy)
          if let rebound = dips.averageRebound {
            MiniStat(title: "a month later", value: rebound.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())),
                     color: rebound >= 0 ? Palette.gain : Palette.loss)
          }
        }
      }
    }
  }

  @ViewBuilder
  private var leadersSection: some View {
    let leaders = flock.leaders(holding: symbol)
    if !leaders.isEmpty {
      ReportSection(title: "Top Investors Holding It", systemImage: "trophy.fill", isLocked: false, message: "") {
        VStack(spacing: 12) {
          ForEach(Array(leaders.prefix(4).enumerated()), id: \.element.id) { index, investor in
            NavigationLink(value: HomeScreen.investor(investor.id)) {
              HStack(spacing: 12) {
                InvestorAvatar(investor: investor, size: 36)
                VStack(alignment: .leading, spacing: 1) {
                  Text(investor.nickname)
                    .font(.subheadline.weight(.semibold))
                  Text("\((investor.portfolio.weight(of: symbol) ?? 0).formatted(.percent.precision(.fractionLength(0)))) of their portfolio")
                    .font(.caption)
                    .foregroundStyle(Palette.secondaryText)
                }
                Spacer()
                Text(investor.yearReturn, format: .percent.precision(.fractionLength(0)).sign(strategy: .always()))
                  .font(.subheadline.weight(.bold).monospacedDigit())
                  .foregroundStyle(investor.yearReturn >= 0 ? Palette.gain : Palette.loss)
                DisclosureChevron()
              }
              .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .proLocked(!isPro && index >= 1, message: "See every top investor holding \(symbol)", feature: .investors, prompt: index == 1)
          }
        }
      }
    }
  }

  // MARK: Actions

  private func copyZone(_ zone: ClosedRange<Double>, kind: AlertKind) {
    guard let holding else {
      showsAddStock = true
      return
    }
    guard AlertLimits.canAddAlert(in: modelContext, isPro: isPro) else {
      tour = .alerts
      return
    }
    suggestion = PlanRequest(holding: holding, suggestion: AlertRule(kind: kind, lower: zone.lowerBound, upper: zone.upperBound))
  }
}

private struct ReportSection<Content: View>: View {
  var title: LocalizedStringKey
  var systemImage: String
  var isLocked: Bool
  var message: LocalizedStringKey
  @ViewBuilder var content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Label(title, systemImage: systemImage)
          .font(.headline)
        Spacer()
        if isLocked { ProBadge() }
      }
      content
        .proLocked(isLocked, message: message, feature: .crowd)
    }
    .padding(18)
    .cardStyle()
  }
}

struct MiniStat: View {
  var title: LocalizedStringKey
  var value: String
  var color: Color = .primary

  var body: some View {
    VStack(spacing: 4) {
      // A number is never broken across lines: like Stocks and Wallet, it stays in one piece and gently shrinks to
      // fit its tile instead ("−3 188,23 €" never becomes "−3" over "188,23 €").
      Text(StatTile.keepingCurrencyAttached(value))
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .allowsTightening(true)
      .font(.title3.bold().monospacedDigit())
      .foregroundStyle(color)
      Text(title)
        .font(.caption.weight(.medium))
        .foregroundStyle(Palette.secondaryText)
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, 12)
    .padding(.horizontal, 8)
    .frame(maxHeight: .infinity)
    .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 14))
    .accessibilityElement(children: .combine)
  }
}

/// A small colored dot before a legend word.
private struct LegendDotLabelStyle: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack(spacing: 5) {
      configuration.icon.font(.caption2).imageScale(.small)
      configuration.title.foregroundStyle(.primary)
    }
  }
}

/// Where most of one side's alerts sit: the middle half of their prices, and how far that is from today.
struct CrowdRange {
  var count: Int
  var low: Double
  var high: Double
  var today: Double

  init?(levels: [Double], today: Double) {
    let sorted = levels.filter { $0 > 0 }.sorted()
    guard !sorted.isEmpty, today > 0 else { return nil }
    count = sorted.count
    low = sorted[sorted.count / 4]
    high = sorted[min(sorted.count - 1, sorted.count * 3 / 4)]
    self.today = today
  }

  /// "8–12%", or one number when the range is tight.
  var distanceText: String {
    let a = abs(low / today - 1), b = abs(high / today - 1)
    let near = min(a, b), far = max(a, b)
    let whole = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(0))
    return far - near < 0.01 ? far.formatted(whole) : "\(Int((near * 100).rounded()))–\(far.formatted(whole))"
  }
}

/// One price line, low on the left and high on the right: the buyers' range in green, the sellers' in red, today as
/// a white pin with its price, and the person's own buy zone as an amber tick.
struct CrowdPriceLine: View {
  var today: Double
  var buy: CrowdRange?
  var sell: CrowdRange?
  var mine: Double?
  var format: (Double) -> String

  private var bounds: ClosedRange<Double> {
    let values = [today, buy?.low, buy?.high, sell?.low, sell?.high, mine].compactMap { $0 }
    let low = values.min() ?? today, high = values.max() ?? today
    let pad = max((high - low) * 0.12, today * 0.02)
    return (low - pad)...(high + pad)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      GeometryReader { geometry in
        let width = geometry.size.width
        let span = bounds.upperBound - bounds.lowerBound
        let x = { (value: Double) in width * (value - bounds.lowerBound) / span }
        ZStack(alignment: .leading) {
          Capsule().fill(.quaternary).frame(height: 10)
          if let buy {
            Capsule().fill(Palette.buy).frame(width: max(10, x(buy.high) - x(buy.low)), height: 10).offset(x: x(buy.low))
          }
          if let sell {
            Capsule().fill(Palette.sell).frame(width: max(10, x(sell.high) - x(sell.low)), height: 10).offset(x: x(sell.low))
          }
          if let mine {
            Capsule().fill(Palette.amber).frame(width: 4, height: 24).offset(x: x(mine) - 2)
          }
          VStack(spacing: 4) {
            Text("Today")
              .font(.caption2.weight(.bold))
            Circle().fill(.primary).frame(width: 14, height: 14)
              .overlay(Circle().strokeBorder(Palette.canvas, lineWidth: 2))
          }
          .fixedSize()
          .offset(x: x(today) - 14, y: -10)
        }
        .frame(height: 44, alignment: .bottom)
      }
      .frame(height: 44)
      HStack {
        Text(format(bounds.lowerBound))
        Spacer()
        Text(format(today)).fontWeight(.semibold)
        Spacer()
        Text(format(bounds.upperBound))
      }
      .font(.caption.monospacedDigit())
      .foregroundStyle(Palette.secondaryText)
      if mine != nil {
        Label("Your buy zone", systemImage: "line.diagonal")
          .font(.caption.weight(.semibold))
          .foregroundStyle(Palette.amberText)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Prices investors are waiting for")
    .accessibilityValue(Text("Today \(format(today))") + Text(buy.map { ", buyers around \(format($0.low)) to \(format($0.high))" } ?? "") + Text(sell.map { ", sellers around \(format($0.low)) to \(format($0.high))" } ?? ""))
  }
}
