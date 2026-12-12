import SwiftData
import SwiftUI

/// A one-minute morning routine, ready before the US open: how your stocks did in the last session, your closest plans, how you feel about the market (shared
/// anonymously with the flock, which answers back with everyone's mood), a flock question, a lesson, and your streak.
struct DailyBriefView: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(\.dismiss) private var dismiss
  @Environment(QuoteStore.self) private var quotes
  @Environment(FlockService.self) private var flock
  @Environment(ProgressStore.self) private var progress
  @State private var step = 0

  /// Development only: `-briefFinish` opens the brief on its last screen, for checking the streak.
  private static var debugStartsAtFinish: Bool {
    #if DEBUG
    ProcessInfo.processInfo.arguments.contains("-briefFinish")
    #else
    false
    #endif
  }
  @State private var celebration = 0
  @State private var vote: Bool?
  @State private var didRecord = false
  @State private var feeling: FlockFeeling?
  @State private var action: FlockAction?
  @State private var didCheckIn = false

  private enum Step {
    case movers, week, plans, ahead, results, mood, crowd, discover, you, history, question, lesson, finish
  }

  /// Weekends and market holidays get their own brief: nothing traded today, so it recaps the week and looks ahead to
  /// the next session instead of showing a day's moves that already happened. Worked out once, when the brief opens.
  @State private var quietDay: WeekRecap.Reason?
  @State private var didPickKind = false

  private var recap: WeekRecap? {
    quietDay.map { WeekRecap.make(reason: $0, holdings: holdings, quotes: quotes.quotes, toBase: quotes.toBase) }
  }

  /// The mood check-in appears once the flock is live, since its answer is the flock's own mood.
  private var stepList: [Step] {
    let opening: [Step] = quietDay == nil ? [.movers, .plans] : [.week, .plans, .ahead]
    let calls: [Step] = VoteLog.earlier().isEmpty ? [] : [.results]
    let me: [Step] = summary.hasPositions ? [.you, .history] : []
    return opening + calls + (flock.isAvailable ? [.mood, .crowd] : []) + [.discover] + me + [.question, .lesson, .finish]
  }

  private var steps: Int { stepList.count }
  private var current: Step { stepList[min(step, stepList.count - 1)] }

  private var summary: PortfolioSummary {
    PortfolioSummary(holdings: holdings, quotes: quotes.quotes, baseCurrency: quotes.baseCurrency, convert: quotes.toBase)
  }

  @State private var votesCast = 0
  /// The hit rate of the user's calls, scored once as the brief opens.
  @State private var record: (right: Int, total: Int) = (0, 0)
  private var movers2 = MarketMovers.shared
  @State private var changingMind = false
  /// Years of each owned stock's own past, for the history step, by symbol.
  @State private var pasts: [String: StockHistoryInsights] = [:]
  /// The S&P 500 (through SPY), to put the user's day next to the market's.
  @State private var market: Quote?
  /// Picked once when the brief opens, so voting never swaps the questions under the user's finger.
  @State private var pickedVotes: [String]?

  /// Up to three stocks to vote on, watched-only ones first, so the flock hears about every stock people follow.
  private var voteSymbols: [String] { pickedVotes ?? freshVoteSymbols }

  /// Up to three stocks to vote on, never one already voted on this week: the person's own first (watched before owned,
  /// so the flock hears about everything people follow), then stocks from the wider list in an order of their own,
  /// different for every person and every week, so votes spread across the less popular names too and every stock
  /// in the flock gets heard.
  private var freshVoteSymbols: [String] {
    let watched = holdings.filter { !$0.isOwned }.map(\.symbol)
    let owned = holdings.filter(\.isOwned).map(\.symbol)
    let own = (watched + owned).filter { flock.userVote(for: $0) == nil }
    // A stable hash (Swift's own changes every launch), so a person keeps the same order all week.
    var seed = (FlockConfiguration.installID + FlockCalendar.weekKey()).utf8.reduce(UInt64(5381)) { ($0 << 5) &+ $0 &+ UInt64($1) }
    let others = (MarketMovers.popular + flock.overview.trending.map(\.symbol))
      .filter { !own.contains($0) && flock.userVote(for: $0) == nil }
      .map { symbol -> (String, UInt64) in
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return (symbol, seed)
      }
      .sorted { $0.1 < $1.1 }
      .map(\.0)
    let picks = Array(NSOrderedSet(array: own + others).array.compactMap { $0 as? String }.prefix(3))
    return picks.isEmpty ? [flock.overview.trending.first?.symbol ?? "AAPL"] : picks
  }

  private var voteSymbol: String {
    voteSymbols.first ?? "AAPL"
  }

  var body: some View {
    NavigationStack {
      Group {
    VStack(spacing: 0) {
      // One screen at a time, like the intro: the next one fades up in place (a calm crossfade with a small lift),
      // each in its own scroll view starting at the top, so screens of different heights never jump or slide.
      ZStack {
        ScrollView {
          Group {
            switch current {
            case .movers: movers
            case .week: week
            case .ahead: ahead
            case .plans: plans
            case .results: results
            case .discover: discover
            case .you: you
            case .history: history
            case .mood: mood
            case .crowd: crowd
            case .question: question
            case .lesson: lesson
            case .finish: finish
            }
          }
          .padding(20)
          .frame(maxWidth: 600)
          .frame(maxWidth: .infinity)
          .dipwiseNoSideScroll()
        }
        .id(step)
        // The system's own soft change: the old screen blurs away as the new one comes into focus, in place.
        .transition(reduceMotion ? AnyTransition.opacity : AnyTransition(BlurReplaceTransition(configuration: .upUp)))
      }
      .frame(maxHeight: .infinity)
      Button(action: next) {
        Text(step == steps - 1 ? "Done" : "Continue")
          .font(.headline)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 8)
      }
      .buttonStyle(.dipwisePrimary)
      .disabled((current == .question && vote == nil) || (current == .mood && !didCheckIn && (feeling == nil || action == nil)))
      .padding(20)
      .frame(maxWidth: 600)
    }
    .background(Palette.canvas)
    .dipwiseHomeScreens()
    // The same bar as every sheet: the X where every X is, the progress in the middle, the streak at the end.
    #if os(macOS)
    // A Mac sheet has no bar of its own here, so the brief draws its row: room for the sheet's X at the leading edge
    // (drawn by the sheet, in the same spot as on every sheet), the progress, and the streak. Nothing sits under the X.
    .safeAreaInset(edge: .top, spacing: 0) {
      HStack(spacing: 14) {
        Color.clear.frame(width: 34, height: 1)
        Spacer(minLength: 0)
        progressBar
        Spacer(minLength: 0)
        Color.clear.frame(width: 34, height: 1)
      }
      .padding(.leading, 10)
      .padding(.trailing, 16)
      .frame(height: 52)
    }
    .dipwiseSheetClose { dismiss() }
    #else
    .toolbar {
      ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
      ToolbarItem(placement: .principal) { progressBar }
    }
    #endif
    .navigationBarTitleDisplayMode(.inline)
      }
      .dipwiseSheetBars()
    }
    .onAppear {
      guard !didPickKind else { return }
      didPickKind = true
      // The stocks to vote on are chosen once, as the brief opens, so they never change while it's in use.
      if pickedVotes == nil { pickedVotes = freshVoteSymbols }
      quietDay = WeekRecap.reason(quotes: holdings.compactMap { quotes[$0.symbol] })
      record = VoteLog.score(prices: quotes.quotes.mapValues(\.price))
      if Self.debugStartsAtFinish {
        step = steps - 1
        if !progress.isBriefDoneToday { progress.record(.brief) }
        celebration += 1
      }
    }
    .overlay { Confetti(trigger: celebration) }
    .sensoryFeedback(.success, trigger: celebration)
    .sensoryFeedback(.selection, trigger: step)
  }

  // MARK: Header

  private var progressBar: some View {
    GeometryReader { geometry in
      ZStack(alignment: .leading) {
        Capsule().fill(.quaternary)
        Capsule().fill(Palette.buy)
          .frame(width: geometry.size.width * Double(step + 1) / Double(steps))
      }
    }
    .frame(width: 180, height: 12)
    .animation(.snappy, value: step)
    .accessibilityElement()
    .accessibilityLabel("Step \(step + 1) of \(steps)")
  }

  /// Before the open (or on a weekend) the brief recaps the last session; once the market is open, it's today's moves.
  static var sessionLine: String {
    let greeting = DayPeriod(date: .now).greeting
    switch MarketClock.phase() {
    case .open, .afterHours: return String(localized: "\(greeting)! Here's how your stocks are moving today.")
    default: return String(localized: "\(greeting)! Here's how your stocks closed in the last session.")
    }
  }

  // MARK: Steps

  /// The weekend's first step: the week behind, day by day, and the stocks that moved most.
  @ViewBuilder
  private var week: some View {
    if let recap {
      VStack(alignment: .leading, spacing: 18) {
        OwlSays(text: LocalizedStringKey(recap.greeting))
        if recap.days.isEmpty {
          EmptyHint(systemImage: "binoculars", text: "Add a few stocks and the owl will recap every week for you.")
        } else {
          VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
              Text(summary.hasPositions ? "Your week" : "Your stocks this week")
                .font(.headline)
              Spacer()
              if let change = recap.weekChange {
                ChangeBadge(change: change, caption: recap.weekAmount.map { quotes.formatBase($0) })
                  .font(.headline)
              }
            }
            WeekStrip(days: recap.days)
            if let line = recap.weekLine {
              Text(line)
                .font(.footnote)
                .foregroundStyle(Palette.secondaryText)
            }
          }
          .padding(18)
          .cardStyle()
          VStack(spacing: 0) {
            ForEach(recap.movers) { mover in
              HStack(spacing: 12) {
                TickerBadge(symbol: mover.symbol, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                  Text(mover.symbol).font(.headline)
                  Text(mover.price)
                    .lineLimit(1)
                    .dipwiseScale(0.5)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.primary)
                }
                Spacer()
                ChangeBadge(change: mover.change, caption: String(localized: "this week"))
                  .font(.headline)
              }
              .padding(14)
              .accessibilityElement(children: .combine)
              if mover.id != recap.movers.last?.id {
                Divider().padding(.leading, 64)
              }
            }
          }
          .cardStyle()
        }
      }
    }
  }

  /// The weekend's look ahead: when the market opens again, in the user's own time, and the dividends due.
  @ViewBuilder
  private var ahead: some View {
    if let recap {
      VStack(alignment: .leading, spacing: 18) {
        OwlSays(text: "A calm day is the best time to plan. Here's what's coming.")
        HStack(spacing: 14) {
          Image(systemName: "bell.and.waves.left.and.right.fill")
            .font(.title3.weight(.semibold))
            .foregroundStyle(Palette.buy)
            .frame(width: 48, height: 48)
            .background(Palette.buy.opacity(0.14), in: .circle)
            .accessibilityHidden(true)
          VStack(alignment: .leading, spacing: 3) {
            Text("The market opens again")
              .font(.subheadline)
              .foregroundStyle(Palette.secondaryText)
            Text(recap.nextOpen.formatted(.dateTime.weekday(.wide).hour().minute()))
              .font(.title3.bold())
            Text("Your alerts are ready. Dippy checks the first prices for you.")
              .font(.footnote)
              .foregroundStyle(Palette.secondaryText)
              .fixedSize(horizontal: false, vertical: true)
          }
          Spacer(minLength: 0)
        }
        .padding(18)
        .cardStyle()
        .accessibilityElement(children: .combine)

        VStack(alignment: .leading, spacing: 12) {
          Label("Dividends coming", systemImage: "leaf.fill")
            .font(.headline)
            .foregroundStyle(Palette.buy)
          if recap.dividends.isEmpty {
            Text("None of your stocks pays a dividend in the next week.")
              .font(.subheadline)
              .foregroundStyle(Palette.secondaryText)
          } else {
            ForEach(recap.dividends) { dividend in
              HStack {
                Text(dividend.symbol).font(.subheadline.bold())
                Text(dividend.date.formatted(.dateTime.weekday(.wide).day().month()))
                  .font(.subheadline)
                  .foregroundStyle(Palette.secondaryText)
                Spacer()
                Text(dividend.amount)
                  .font(.subheadline.weight(.semibold).monospacedDigit())
                  .foregroundStyle(Palette.gain)
              }
              .accessibilityElement(children: .combine)
            }
          }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
      }
    }
  }

  private var movers: some View {
    VStack(alignment: .leading, spacing: 18) {
      OwlSays(text: LocalizedStringKey(Self.sessionLine))
      let movers = holdings.compactMap { holding in quotes[holding.symbol].map { (holding, $0) } }
        .sorted { abs($0.1.change) > abs($1.1.change) }
        .prefix(5)
      if movers.isEmpty {
        EmptyHint(systemImage: "binoculars", text: "Add a few stocks and the owl will report on them every day.")
      } else {
        if summary.hasPositions { dayHero }
        VStack(spacing: 0) {
          ForEach(Array(movers), id: \.0.id) { holding, quote in
            HStack(spacing: 12) {
              TickerBadge(symbol: holding.symbol, size: 38)
              VStack(alignment: .leading, spacing: 2) {
                Text(holding.symbol).font(.headline)
                Text(quote.formatted(quote.price))
                  .lineLimit(1)
                  .dipwiseScale(0.5)
                  .font(.subheadline.monospacedDigit())
                  .foregroundStyle(.primary)
              }
              Spacer()
              ChangeBadge(change: quote.change)
                .font(.headline)
            }
            .padding(14)
            .accessibilityElement(children: .combine)
          }
        }
        .cardStyle()
      }
    }
  }

  private var plans: some View {
    VStack(alignment: .leading, spacing: 18) {
      let nearest = Array(summary.nearestAlerts.prefix(3))
      if let first = nearest.first, let quote = quotes[first.symbol], let distance = first.distance(for: quote) {
        OwlSays(text: distance == 0
                ? "\(first.symbol) is in your \(first.kind.title.lowercased()) right now. Time to check your plan."
                : "\(first.symbol) is \(distance.formatted(.percent.precision(.fractionLength(1)))) from your \(first.kind.title.lowercased()).")
        ForEach(nearest) { alert in
          VStack(alignment: .leading, spacing: 8) {
            AlertCard(alert: alert, quote: quotes[alert.symbol])
            if let quote = quotes[alert.symbol], let odds = AlertOdds(rule: alert.rule, quote: quote), (alert.distance(for: quote) ?? 0) > 0 {
              Label(odds.headline, systemImage: "dice.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.amberText)
                .padding(.leading, 6)
            }
          }
        }
      } else {
        OwlSays(text: "No plans yet. Set a buy zone on a stock and I'll track how close it gets every day.")
      }
    }
  }

  /// The day in one card: the portfolio's move, big and white, and what it is in money.
  private var dayHero: some View {
    let isUp = summary.dayChange >= 0
    return VStack(alignment: .leading, spacing: 10) {
      Text("Your portfolio today")
        .font(.subheadline.weight(.semibold))
      HStack(alignment: .firstTextBaseline, spacing: 10) {
        Image(systemName: isUp ? "arrow.up.right" : "arrow.down.right")
          .font(.title.weight(.heavy))
          .foregroundStyle(isUp ? Palette.buy : Palette.sell)
          .accessibilityHidden(true)
        Text(summary.dayChange, format: .percent.precision(.fractionLength(1)).sign(strategy: .always()))
          .heroNumber()
          .foregroundStyle(isUp ? Palette.buy : Palette.sell)
          .lineLimit(1)
          .minimumScaleFactor(0.5)
          .contentTransition(.numericText())
      }
      Text("\(isUp ? "+" : "")\(quotes.formatBase(summary.dayChangeAmount)) · \(quotes.formatBase(summary.totalValue)) in total")
        .font(.subheadline.weight(.semibold).monospacedDigit())
    }
    .foregroundStyle(.white)
    .padding(20)
    .frame(maxWidth: .infinity, alignment: .leading)
    .heroCardStyle()
    .accessibilityElement(children: .combine)
  }

  /// Yesterday's calls, scored: did the price go the way you said? A running hit rate, a reason to come back.
  private var results: some View {
    let calls = Array(VoteLog.earlier().prefix(5))
    let rightNow = calls.filter { call in quotes[call.symbol].map { VoteLog.isRight(call, now: $0.price) } ?? false }
    return VStack(alignment: .leading, spacing: 18) {
      OwlSays(text: rightNow.count == calls.count && !calls.isEmpty ? "Every call you made is right so far. Sharp eyes!"
              : "Here's how your calls are doing.")
      if record.total > 0 {
        VStack(alignment: .leading, spacing: 6) {
          Text("Your hit rate")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white.opacity(0.8))
          Text(Double(record.right) / Double(record.total), format: .percent.precision(.fractionLength(0)))
            .heroNumber()
            .foregroundStyle(Palette.buy)
          Text("\(record.right) of \(record.total) calls right")
            .font(.subheadline)
            .foregroundStyle(.white.opacity(0.85))
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .heroCardStyle()
      }
      VStack(spacing: 0) {
        ForEach(Array(calls.enumerated()), id: \.element) { index, call in
          let price = quotes[call.symbol]?.price ?? MarketMovers.shared.quotes.first { $0.symbol == call.symbol }?.price
          let change = price.map { $0 / call.price - 1 }
          let isRight = price.map { VoteLog.isRight(call, now: $0) }
          HStack(spacing: 12) {
            TickerBadge(symbol: call.symbol, size: 40)
            VStack(alignment: .leading, spacing: 2) {
              Text(call.symbol).font(.headline)
              Text(call.bullish ? "You said up" : "You said down")
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
            }
            Spacer()
            if let change {
              Text(change, format: .percent.precision(.fractionLength(1)).sign(strategy: .always()))
                .font(.headline.monospacedDigit())
                .foregroundStyle(change >= 0 ? Palette.gain : Palette.loss)
            }
            Image(systemName: isRight == true ? "checkmark.circle.fill" : (isRight == false ? "xmark.circle.fill" : "clock"))
              .font(.title3)
              .foregroundStyle(isRight == true ? Palette.buy : (isRight == false ? Palette.sell : Palette.secondaryText))
              .accessibilityLabel(isRight == true ? "Right so far" : (isRight == false ? "Not yet" : "Waiting"))
          }
          .padding(.horizontal, 16)
          .padding(.vertical, 12)
          .accessibilityElement(children: .combine)
          if index < calls.count - 1 { Divider().padding(.leading, 68) }
        }
      }
      .cardStyle()
    }
  }

  /// Something new every day: the stock the flock is rushing into and a fresh dip, both outside your portfolio.
  private var discover: some View {
    let held = Set(holdings.map(\.symbol))
    let rush = flock.overview.trending.first { !held.contains($0.symbol) }
    let dip = DipScanner.dips(in: movers2.quotes, filter: .fromHigh).first { !held.contains($0.quote.symbol) }
    return VStack(alignment: .leading, spacing: 18) {
      OwlSays(text: "Two things worth a look today.")
      VStack(spacing: 0) {
        if let rush {
          discoverRow(symbol: rush.symbol, title: "The flock's rush", detail: String(localized: "\(rush.alertsThisWeek) new alerts this week"),
                      systemImage: "flame.fill", tint: Palette.amber)
        }
        if rush != nil && dip != nil { Divider().padding(.leading, 68) }
        if let dip {
          discoverRow(symbol: dip.quote.symbol, title: "Furthest below its high", detail: String(localized: "\(dip.label(for: .fromHigh)) below its 1-year high"),
                      systemImage: "arrow.down.right", tint: Palette.sell)
        }
        if rush == nil && dip == nil {
          ProgressView().frame(maxWidth: .infinity, minHeight: 120)
        }
      }
      .cardStyle()
      Text("Information, not advice.")
        .font(.caption)
        .foregroundStyle(Palette.secondaryText)
    }
    .task {
      if flock.overview.trending.isEmpty { await flock.loadOverview() }
      await movers2.load(adding: holdings.map(\.symbol))
    }
  }

  /// Information only, nothing to tap: the brief is a one-minute routine, and leaving it halfway loses the streak.
  private func discoverRow(symbol: String, title: LocalizedStringKey, detail: String, systemImage: String, tint: Color) -> some View {
    HStack(spacing: 12) {
      TickerBadge(symbol: symbol, size: 40)
      VStack(alignment: .leading, spacing: 2) {
        Label(title, systemImage: systemImage)
          .font(.caption.weight(.semibold))
          .foregroundStyle(tint)
        Text(CompanyDirectory.name(for: symbol) ?? symbol).font(.headline)
        Text(detail).font(.subheadline).foregroundStyle(Palette.secondaryText)
      }
      Spacer(minLength: 0)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .accessibilityElement(children: .combine)
  }

  /// Your numbers: things no broker shows. How today ranks among your whole year, your green-day streak, how far
  /// you are from your own high, today against the S&P 500, and what your dividends earn every day.
  private var you: some View {
    let stats = BriefStats(summary: summary, market: market)
    let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    return VStack(alignment: .leading, spacing: 18) {
      OwlSays(text: "Your numbers. You won't find these anywhere else.")
      if let headline = stats.headline {
        VStack(alignment: .leading, spacing: 8) {
          Label("Today, ranked", systemImage: stats.isUpDay ? "trophy.fill" : "cloud.rain.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(stats.isUpDay ? Palette.amber : .white)
          Text(headline)
            .font(.title2.bold())
            .fixedSize(horizontal: false, vertical: true)
          Text("Out of every trading day in the past year.")
            .font(.subheadline)
            .opacity(0.85)
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .heroCardStyle()
        .accessibilityElement(children: .combine)
      }
      LazyVGrid(columns: columns, spacing: 12) {
        if let versus = stats.versusMarket {
          StatTile(title: versus >= 0 ? "Ahead of the S&P 500" : "Behind the S&P 500",
                   value: String(localized: "\(abs(versus * 100).formatted(.number.precision(.fractionLength(1)))) pts"),
                   systemImage: "flag.checkered", tint: versus >= 0 ? Palette.gain : Palette.loss)
        }
        StatTile(title: stats.redStreak > 0 ? "Red days in a row" : "Green days in a row",
                 value: (stats.redStreak > 0 ? stats.redStreak : stats.greenStreak).formatted(),
                 systemImage: stats.redStreak > 0 ? "cloud.rain.fill" : "flame.fill",
                 tint: stats.redStreak > 0 ? Palette.loss : Palette.amber)
        if let fromHigh = stats.fromHigh {
          StatTile(title: "From your 1-year high",
                   value: fromHigh > -0.0005 ? String(localized: "At the top") : fromHigh.formatted(.percent.precision(.fractionLength(1))),
                   systemImage: "mountain.2.fill", tint: Palette.buy)
        }
        StatTile(title: "Dividends every day", value: quotes.formatBase(stats.dividendsPerDay),
                 systemImage: "leaf.fill", tint: Palette.gain)
      }
    }
    .task {
      if market == nil { market = try? await QuoteService().quote(for: "SPY") }
      await loadPasts()
    }
  }

  /// The biggest positions' own history, loaded a step early so the next screen is ready.
  private func loadPasts() async {
    let symbols = summary.positions.sorted { $0.weight > $1.weight }.prefix(6).map(\.holding.symbol)
    for symbol in symbols where pasts[symbol] == nil {
      if let insights = await LongHistory.insights(for: symbol) { pasts[symbol] = insights }
    }
  }

  /// From your stocks' own past: how long the one furthest below its high took to come back after its big falls,
  /// and which of your stocks has the clearest record in this month. Worked out from years of prices, on the device.
  private var history: some View {
    let positions = summary.positions.sorted { $0.weight > $1.weight }
    // The owned stock furthest below its 1-year high, among those with recoveries to show.
    let bounce = positions
      .filter { pasts[$0.holding.symbol]?.averageDays != nil }
      .min { fromHigh($0.quote) < fromHigh($1.quote) }
    // The clearest month: the most one-sided record, up or down.
    let season = positions
      .compactMap { position -> (String, StockHistoryInsights)? in
        guard let past = pasts[position.holding.symbol], past.monthResults.count >= 3 else { return nil }
        return (position.holding.symbol, past)
      }
      .max { lhs, rhs in
        let a = abs(Double(lhs.1.upYears) / Double(lhs.1.monthResults.count) - 0.5)
        let b = abs(Double(rhs.1.upYears) / Double(rhs.1.monthResults.count) - 0.5)
        return a == b ? abs(lhs.1.averageMonth ?? 0) < abs(rhs.1.averageMonth ?? 0) : a < b
      }
    return VStack(alignment: .leading, spacing: 18) {
      OwlSays(text: "Your stocks have been here before. Here's what happened.")
      if let bounce, let past = pasts[bounce.holding.symbol], past.averageDays != nil {
        VStack(alignment: .leading, spacing: 10) {
          HStack(spacing: 12) {
            TickerBadge(symbol: bounce.holding.symbol, size: 40)
            Label("Bouncing back", systemImage: "arrow.uturn.up")
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(Palette.buy)
            Spacer(minLength: 0)
          }
          RecoveryChart(insights: past)
          if let line = past.recoveryLine(symbol: bounce.holding.symbol) {
            Text(line)
              .font(.subheadline)
              .foregroundStyle(Palette.secondaryText)
              .fixedSize(horizontal: false, vertical: true)
          }
          let below = fromHigh(bounce.quote)
          if below < -0.02 {
            Text("Today it's \(abs(below).formatted(.percent.precision(.fractionLength(0)))) below its 1-year high.")
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(Palette.amberText)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .accessibilityElement(children: .combine)
      }
      if let (symbol, past) = season, let line = past.seasonLine(symbol: symbol) {
        VStack(alignment: .leading, spacing: 12) {
          HStack(spacing: 12) {
            TickerBadge(symbol: symbol, size: 40)
            Label("Every \(past.monthName)", systemImage: "calendar")
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(Palette.amberText)
            Spacer(minLength: 0)
          }
          Text(line)
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
          SeasonChart(results: past.monthResults)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .accessibilityElement(children: .combine)
      }
      if bounce == nil && season == nil {
        ProgressView().frame(maxWidth: .infinity, minHeight: 160)
      }
      Text("Past prices, not a promise.")
        .font(.caption)
        .foregroundStyle(Palette.secondaryText)
    }
    .task { await loadPasts() }
  }

  /// How far a stock closed below its 1-year high, 0 at the high.
  private func fromHigh(_ quote: Quote) -> Double {
    guard let high = quote.closes.max(), high > 0 else { return 0 }
    return min(0, quote.price / high - 1)
  }

  private var mood: some View {
    VStack(alignment: .leading, spacing: 18) {
      OwlSays(text: flock.previousCheckIn != nil && feeling == nil ? "Last time, this is how you saw it. Still the same?" : "Where do you see the market heading this week?")
      if !didCheckIn, feeling == nil, let previous = flock.previousCheckIn {
        // Yesterday's answer, one tap to keep it, so the flock's mood moves with real changes of mind.
        VStack(alignment: .leading, spacing: 12) {
          HStack(spacing: 12) {
            Image(systemName: previous.feeling.systemImage)
              .font(.title2)
              .foregroundStyle(previous.feeling.tint)
            VStack(alignment: .leading, spacing: 2) {
              Text(previous.feeling.title).font(.headline)
              Label(previous.action.title, systemImage: previous.action.systemImage)
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
            }
            Spacer(minLength: 0)
            Text(previousDayLabel(previous.day))
              .font(.caption.weight(.semibold))
              .foregroundStyle(Palette.secondaryText)
          }
          .padding(14)
          .background(Palette.card, in: .rect(cornerRadius: 18))
          HStack(spacing: 10) {
            Button {
              feeling = previous.feeling
              action = previous.action
              next()
            } label: {
              Label("Still the Same", systemImage: "checkmark")
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.dipwisePrimary)
            Button {
              withAnimation(.smooth) { changingMind = true }
            } label: {
              Label("It Changed", systemImage: "arrow.triangle.2.circlepath")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
            .tint(Palette.buy)
          }
        }
        .opacity(changingMind ? 0 : 1)
      }
      if flock.previousCheckIn == nil || feeling != nil || changingMind || didCheckIn {
        HStack(spacing: 8) {
          ForEach(FlockFeeling.allCases) { option in
            Button {
              withAnimation(.snappy) { feeling = option }
            } label: {
              VStack(spacing: 6) {
                Image(systemName: option.systemImage)
                  .font(.title2)
                  .foregroundStyle(option.tint)
                  .frame(height: 30)
                Text(option.title)
                  .font(.caption.weight(.semibold))
                  .lineLimit(1)
                  .dipwiseScale(0.6)
              }
              .frame(maxWidth: .infinity)
              .padding(.vertical, 12)
              .background(feeling == option ? AnyShapeStyle(Palette.green.opacity(0.18)) : AnyShapeStyle(Palette.card), in: .rect(cornerRadius: 16))
              .overlay {
                RoundedRectangle(cornerRadius: 16).strokeBorder(feeling == option ? Palette.green : .clear, lineWidth: 2)
              }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(feeling == option ? .isSelected : [])
          }
        }
        .sensoryFeedback(.selection, trigger: feeling)
        if feeling != nil {
          Text("And what are you doing this week?")
            .font(.headline)
            .transition(.opacity)
          FlowLayout(spacing: 8) {
            ForEach(FlockAction.allCases) { option in
              // Picking only selects; Continue sends it, so nothing on the screen moves under the finger.
              Button {
                withAnimation(.snappy) { action = option }
              } label: {
                Label(option.title, systemImage: option.systemImage)
                  .font(.subheadline.weight(.semibold))
                  .padding(.horizontal, 14)
                  .padding(.vertical, 10)
                  .background(action == option ? AnyShapeStyle(Palette.green) : AnyShapeStyle(Palette.card), in: .capsule)
                  .foregroundStyle(action == option ? AnyShapeStyle(.white) : AnyShapeStyle(option.tint))
              }
              .buttonStyle(.plain)
            }
          }
          .transition(.opacity)
        }
        Label("Anonymous. Only your answer counts, never who you are.", systemImage: "lock.fill")
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
      }
    }
    .task {
      if let mine = flock.myCheckIn {
        feeling = mine.feeling
        action = mine.action
        didCheckIn = true
        await flock.loadSentiment()
      }
    }
  }

  /// "Yesterday", or the weekday, for the previous answer.
  private func previousDayLabel(_ day: String) -> String {
    let yesterday = FlockCalendar.dayKey(for: .now.addingTimeInterval(-86_400))
    if day == yesterday { return String(localized: "Yesterday") }
    let parser = DateFormatter()
    parser.dateFormat = "yyyy-MM-dd"
    return parser.date(from: day).map { $0.formatted(.dateTime.weekday(.wide)) } ?? day
  }

  /// The flock's answer to the user's own check-in, on its own step after Continue.
  private var crowd: some View {
    VStack(alignment: .leading, spacing: 18) {
      OwlSays(text: "Here's where the whole flock sees the market heading.")
      if let sentiment = flock.sentiment {
        FlockSentimentCard(sentiment: sentiment, mine: flock.myCheckIn)
          .transition(.scale(scale: 0.95).combined(with: .opacity))
      } else {
        ProgressView()
          .frame(maxWidth: .infinity, minHeight: 220)
      }
    }
    .task { if flock.sentiment == nil { await flock.loadSentiment() } }
  }

  private var question: some View {
    VStack(alignment: .leading, spacing: 18) {
      OwlSays(text: "Where are your stocks heading in the next 30 days?")
      // Every question on the page at once, so nothing moves while you answer. Each shows the flock's split
      // the moment you vote.
      VStack(spacing: 12) {
        ForEach(voteSymbols, id: \.self) { symbol in
          VoteCard(symbol: symbol, votes: flock.reports[symbol]?.votes ?? FlockVotes(bullish: 0, bearish: 0), userVote: flock.userVote(for: symbol)) { bullish in
            let isFirst = vote == nil
            vote = bullish
            withAnimation(.smooth) { votesCast += 1 }
            Task { await flock.vote(symbol: symbol, bullish: bullish) }
            if let price = quotes[symbol]?.price ?? MarketMovers.shared.quotes.first(where: { $0.symbol == symbol })?.price {
              VoteLog.record(symbol: symbol, bullish: bullish, price: price)
            }
            if isFirst { progress.record(.vote) }
          }
        }
      }
      Label("Anonymous. Your votes build the flock's view of the stocks you follow.", systemImage: "lock.fill")
        .font(.caption)
        .foregroundStyle(Palette.secondaryText)
    }
    .task {
      if pickedVotes == nil { pickedVotes = freshVoteSymbols }
      vote = voteSymbols.compactMap { flock.userVote(for: $0) }.first
      for symbol in voteSymbols {
        // Stocks from the wider list may not be in the person's prices yet: their price comes from the scanner's
        // list, or is fetched, so every card loads the flock's split and takes a vote.
        var price = quotes[symbol]?.price ?? MarketMovers.shared.quotes.first { $0.symbol == symbol }?.price
        if price == nil { price = (try? await QuoteService().quote(for: symbol))?.price }
        if let price { await flock.load(symbol: symbol, currentPrice: price) }
      }
    }
  }

  private var lesson: some View {
    let tip = OwlTip.today
    return VStack(alignment: .leading, spacing: 18) {
      OwlSays(text: "Today's owl wisdom")
      VStack(alignment: .leading, spacing: 10) {
        Label(tip.title, systemImage: "lightbulb.fill")
          .font(.title3.bold())
          .foregroundStyle(Palette.amberText)
        Text(tip.body)
          .font(.body)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(20)
      .frame(maxWidth: .infinity, alignment: .leading)
      .cardStyle()
    }
  }

  private var finish: some View {
    StreakCelebration(progress: progress, trigger: celebration)
      .padding(.top, 8)
  }

  private func next() {
    if current == .mood, !didCheckIn, let feeling, let action {
      didCheckIn = true
      Task { await flock.checkIn(feeling: feeling, action: action) }
    }
    if step < steps - 1 {
      withAnimation(.smooth(duration: 0.5)) { step += 1 }
      if step == steps - 1, !didRecord {
        didRecord = true
        if !progress.isBriefDoneToday {
          progress.record(.brief)
        }
        celebration += 1
      }
    } else {
      dismiss()
    }
  }
}

/// The week's five sessions side by side, like days on a streak: each a green or red disc with its move.
private struct WeekStrip: View {
  var days: [WeekRecap.Day]
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    let columns = typeSize.isAccessibilitySize ? 3 : max(days.count, 1)
    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 12) {
      ForEach(days) { day in
        let isUp = day.change >= 0
        VStack(spacing: 6) {
          Text(day.date.formatted(.dateTime.weekday(.abbreviated)))
            .font(.caption.weight(.semibold))
            .foregroundStyle(Palette.secondaryText)
          Image(systemName: isUp ? "arrow.up" : "arrow.down")
            .font(.subheadline.weight(.heavy))
            .foregroundStyle(isUp ? Palette.gain : Palette.loss)
            .frame(width: 40, height: 40)
            .background((isUp ? Palette.gain : Palette.loss).opacity(0.16), in: .circle)
          Text(day.change.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())))
            .font(.caption.weight(.semibold).monospacedDigit())
            .lineLimit(1)
            .dipwiseScale(0.7)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(day.date.formatted(.dateTime.weekday(.wide))))
        .accessibilityValue(Text(day.change.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always()))))
      }
    }
  }
}

/// The owl with a speech bubble, used to narrate.
struct OwlSays: View {
  var text: LocalizedStringKey

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      // Always awake here: the brief is a conversation, even when the market is closed.
      LivelyOwl(mood: .calm)
        .frame(width: 52, height: 60)
      Text(text)
        .font(.headline)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.card, in: .rect(cornerRadius: 18))
        .overlay {
          RoundedRectangle(cornerRadius: 18).strokeBorder(.quaternary)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
  }
}
