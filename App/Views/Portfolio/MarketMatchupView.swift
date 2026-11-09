import Charts
import SwiftData
import SwiftUI

/// You vs the market, in full: the verdict, both lines, every period, what €10,000 became, month by month, how you
/// hold up when the market falls, risk side by side, and the positions that made the difference.
struct MarketMatchupView: View {
  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @Environment(SubscriptionManager.self) private var subscription
  @AppStorage(BenchmarkChoice.symbolKey) private var benchmark = Benchmark.symbol
  @AppStorage(BenchmarkChoice.nameKey) private var benchmarkName = "S&P 500 (SPY)"
  /// The same choices as Home's chart: 1W to 5Y, or any dates.
  @State private var period: ChartPeriod = Self.startPeriod

  /// Development only: `-matchupPeriod 5y` opens on that range, for checking and screenshots.
  private static var startPeriod: ChartPeriod {
    #if DEBUG
    let arguments = ProcessInfo.processInfo.arguments
    if let index = arguments.firstIndex(of: "-matchupPeriod"), arguments.indices.contains(index + 1),
       let range = ChartRange(rawValue: arguments[index + 1]) { return .preset(range) }
    #endif
    return .preset(.year)
  }

  /// Worked out once per price update or benchmark change, not on every redraw.
  @State private var matchup: MarketMatchup?
  /// Five years of history, loaded only when 5Y or a custom range before last year is picked.
  @State private var longMatchup: MarketMatchup?
  @State private var isLoadingLong = false
  /// Set after the first attempt, so a portfolio without shares shows its explanation instead of loading forever.
  @State private var hasTried = false

  private var needsLong: Bool { period.needsLongHistory(earliestDaily: matchup?.dates.first) }
  /// The matchup the chart, the €10,000 and the contributions read: five years when needed, otherwise the year.
  private var active: MarketMatchup? { needsLong ? longMatchup : matchup }

  var body: some View {
    SmoothLoad(isDataReady: matchup != nil || hasTried, placeholder: MatchupSkeleton()) {
    ScrollView {
      VStack(alignment: .leading, spacing: 28) {
        if let matchup {
          verdict(active)
          periods(matchup)
          if let active {
            growth(active, window: active.window(period))
          }
          months(matchup)
          capture(matchup)
          risk(matchup)
          if let active {
            contributions(active, window: active.window(period))
          }
          Text("Based on today's positions held over the whole period, in your currency at today's exchange rates, and the benchmark's closing prices. Past results don't predict future ones. Not investment advice.")
            .font(.caption)
            .foregroundStyle(Palette.secondaryText)
        } else {
          ContentUnavailableView("Loading \(benchmarkName)…", systemImage: "chart.line.uptrend.xyaxis",
                                 description: Text("Add shares to your stocks to compare your portfolio with the market."))
            .padding(.top, 60)
        }
      }
      .padding(20)
      .dipwiseReadableColumn()
      .frame(maxWidth: .infinity)
      .proLocked(!subscription.isPro, message: "Compare your portfolio with any ETF, index, or stock with Pro", feature: .compare)
    }
    }
    .background(Palette.canvas)
    .navigationTitle("You vs the Market")
    .navigationBarTitleDisplayMode(.inline)
    .task(id: benchmark) {
      await quotes.refresh(symbols: [benchmark])
      matchup = MarketMatchup.make(holdings: holdings, quotes: quotes, benchmark: benchmark)
      hasTried = true
    }
    .onChange(of: quotes.lastUpdated) {
      matchup = MarketMatchup.make(holdings: holdings, quotes: quotes, benchmark: benchmark)
    }
    .task(id: LongKey(needed: needsLong, benchmark: benchmark, holdings: holdings.count)) {
      guard needsLong, longMatchup == nil || longMatchup?.benchmarkSymbol != benchmark else { return }
      isLoadingLong = true
      longMatchup = await MarketMatchup.makeLong(holdings: holdings, quotes: quotes, benchmark: benchmark)
      isLoadingLong = false
    }
  }

  /// "12 months", "5 years", or the custom dates, for the verdict and the €10,000.
  private var periodText: String {
    switch period {
    case .preset(let range):
      switch range {
      case .day: String(localized: "today")
      case .week: String(localized: "1 week")
      case .month: String(localized: "1 month")
      case .threeMonths: String(localized: "3 months")
      case .year: String(localized: "12 months")
      case .fiveYears: String(localized: "5 years")
      }
    case .custom: period.title
    }
  }

  private var shortName: String {
    benchmarkName.components(separatedBy: " (").first ?? benchmarkName
  }

  private let signed = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(1)).sign(strategy: .always())

  // MARK: Verdict and chart

  private func verdict(_ matchup: MarketMatchup?) -> some View {
    let window = matchup.map { $0.window(period) }
    let result = zip2(matchup, window).map { $0.returns(in: $1) } ?? (you: 0, market: 0)
    let gap = result.you - result.market
    let isAhead = gap >= 0
    return VStack(alignment: .leading, spacing: 16) {
      HStack {
        BenchmarkMenu().tint(Brand.mint)
        Spacer()
      }
      if let matchup, let window {
        VStack(alignment: .leading, spacing: 4) {
          Text(isAhead ? "Ahead of \(shortName)" : "Behind \(shortName)")
            .font(.title.bold())
          Text("by \(abs(gap * 100).formatted(.number.precision(.fractionLength(1)))) points over \(periodText)")
            .font(.headline)
            .foregroundStyle(isAhead ? Palette.buy : Palette.sell)
        }
        HStack(spacing: 10) {
          legendTile(title: String(localized: "You"), value: result.you, color: Brand.mint)
          legendTile(title: shortName, value: result.market, color: .white.opacity(0.82))
        }
        MatchupChart(points: matchup.points(in: window), marketName: shortName)
          .frame(height: 210)
      } else {
        // Five years are on their way.
        ProgressView()
          .tint(.white)
          .frame(maxWidth: .infinity, minHeight: 330)
      }
      PeriodPicker(period: $period, presets: [.week, .month, .threeMonths, .year, .fiveYears],
                   earliest: Calendar.current.date(byAdding: .year, value: -5, to: .now) ?? .now)
    }
    .padding(18)
    .heroCardStyle()
  }

  private func zip2<A, B>(_ a: A?, _ b: B?) -> (A, B)? {
    guard let a, let b else { return nil }
    return (a, b)
  }

  private func legendTile(title: String, value: Double, color: Color) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 8) {
        Capsule().fill(color).frame(width: 14, height: 4)
        Text(title)
          .font(.subheadline.weight(.semibold))
          .lineLimit(1)
      }
      Text(value, format: signed)
        .font(.title3.bold().monospacedDigit())
        .foregroundStyle(value >= 0 ? Palette.gain : Palette.loss)
        .lineLimit(1)
        .dipwiseScale(0.6)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(12)
    .background(.white.opacity(0.08), in: .rect(cornerRadius: 14, style: .continuous))
    .accessibilityElement(children: .combine)
  }

  // MARK: Every period

  private func periods(_ matchup: MarketMatchup) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Every Period", subtitle: "Your return, the market's, and the gap")
      VStack(spacing: 0) {
        HStack {
          Text("Period").frame(maxWidth: .infinity, alignment: .leading)
          Text("You").frame(width: 72, alignment: .trailing)
          Text(shortName).lineLimit(1).frame(width: 72, alignment: .trailing)
          Text("Gap").frame(width: 72, alignment: .trailing)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(Palette.secondaryText)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .accessibilityHidden(true)
        ForEach(MarketMatchup.Span.allCases.filter(matchup.isAvailable)) { span in
          let result = matchup.returns(span)
          let gap = result.you - result.market
          Divider().padding(.leading, 16)
          HStack {
            Text(span.longTitle).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading)
            Text(result.you, format: signed).frame(width: 72, alignment: .trailing)
            Text(result.market, format: signed).frame(width: 72, alignment: .trailing)
            Text(gap, format: signed)
              .fontWeight(.bold)
              .foregroundStyle(gap >= 0 ? Palette.gain : Palette.loss)
              .frame(width: 72, alignment: .trailing)
          }
          .font(.subheadline.monospacedDigit())
          .lineLimit(1)
          .dipwiseScale(0.7)
          .padding(.horizontal, 16)
          .padding(.vertical, 12)
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(span.longTitle)
          .accessibilityValue("You \(result.you.formatted(signed)), \(shortName) \(result.market.formatted(signed)), gap \(gap.formatted(signed))")
        }
      }
      .cardStyle()
    }
  }

  // MARK: €10,000

  private func growth(_ matchup: MarketMatchup, window: ClosedRange<Int>) -> some View {
    let amount = 10_000.0
    let result = matchup.growth(of: amount, in: window)
    return VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "If You'd Put In \(quotes.formatBase(amount))", subtitle: "Over \(periodText), in your mix or in \(shortName)")
      HStack(spacing: 12) {
        growthTile(title: "Your mix", value: result.you, isWinner: result.you >= result.market)
        growthTile(title: shortName, value: result.market, isWinner: result.market > result.you)
      }
    }
  }

  private func growthTile(title: String, value: Double, isWinner: Bool) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 6) {
        Text(title)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(Palette.secondaryText)
          .lineLimit(1)
        if isWinner {
          Image(systemName: "trophy.fill")
            .font(.caption)
            .foregroundStyle(Palette.amber)
            .accessibilityLabel("Higher")
        }
      }
      Text(quotes.formatBase(value))
        .font(.title2.bold().monospacedDigit())
        .lineLimit(1)
        .dipwiseScale(0.6)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(16)
    .cardStyle()
    .accessibilityElement(children: .combine)
  }

  // MARK: Month by month

  @ViewBuilder
  private func months(_ matchup: MarketMatchup) -> some View {
    let months = matchup.months
    if months.count >= 3 {
      let beaten = months.filter { $0.difference > 0 }.count
      VStack(alignment: .leading, spacing: 14) {
        SectionHeader(title: "Month by Month", subtitle: "You beat \(shortName) in \(beaten) of \(months.count) months")
        VStack(alignment: .leading, spacing: 10) {
          Chart(months) { month in
            BarMark(x: .value("Month", month.start, unit: .month), y: .value("Gap", month.difference * 100))
              .foregroundStyle(month.difference >= 0 ? Palette.buy : Palette.sell)
              .cornerRadius(3)
          }
          .chartXAxis {
            AxisMarks(values: .stride(by: .month)) { _ in
              AxisValueLabel(format: .dateTime.month(.narrow), centered: true)
            }
          }
          .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
              AxisGridLine()
              AxisValueLabel { if let points = value.as(Double.self) { Text("\(points, format: .number.precision(.fractionLength(0)))") } }
            }
          }
          .frame(height: 150)
          .accessibilityChartDescriptor(MonthsDescriptor(months: months, name: shortName))
          Text("Bars show how many points you were ahead (green) or behind (red) each month.")
            .font(.caption)
            .foregroundStyle(Palette.secondaryText)
        }
        .padding(16)
        .cardStyle()
      }
    }
  }

  // MARK: Down and up markets

  @ViewBuilder
  private func capture(_ matchup: MarketMatchup) -> some View {
    if let capture = matchup.capture {
      VStack(alignment: .leading, spacing: 14) {
        SectionHeader(title: "When the Market Moves", subtitle: "How much of each move you take with you") {
          InfoButton(topic: .risk)
        }
        HStack(spacing: 12) {
          captureTile(systemImage: "arrow.down.right", title: "On falling days",
                      value: capture.down, detail: "For every 1% \(shortName) lost, you lost \(captureText(capture.down))%.",
                      isGood: capture.down < 1)
          captureTile(systemImage: "arrow.up.right", title: "On rising days",
                      value: capture.up, detail: "For every 1% \(shortName) gained, you gained \(captureText(capture.up))%.",
                      isGood: capture.up > 1)
        }
      }
    }
  }

  private func captureText(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(2))) }

  private func captureTile(systemImage: String, title: LocalizedStringKey, value: Double, detail: String, isGood: Bool) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Label(title, systemImage: systemImage)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Palette.secondaryText)
      Text(value, format: .percent.precision(.fractionLength(0)))
        .font(.title.bold().monospacedDigit())
        .foregroundStyle(isGood ? Palette.gain : Palette.amberText)
      Text(detail)
        .font(.caption)
        .foregroundStyle(Palette.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .padding(16)
    .cardStyle()
    .accessibilityElement(children: .combine)
  }

  // MARK: Risk

  private func risk(_ matchup: MarketMatchup) -> some View {
    let mine = matchup.yourRisk
    let theirs = matchup.marketRisk
    let percent = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(1))
    return VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Risk Side by Side", subtitle: "Over the past year")
      VStack(spacing: 0) {
        riskRow("Swings (volatility)", mine.volatility.formatted(percent), theirs.volatility.formatted(percent), isBetter: mine.volatility <= theirs.volatility)
        Divider().padding(.leading, 16)
        riskRow("Deepest fall", mine.maxDrawdown.formatted(percent), theirs.maxDrawdown.formatted(percent), isBetter: mine.maxDrawdown >= theirs.maxDrawdown)
        Divider().padding(.leading, 16)
        riskRow("Worst day", mine.worstDay.formatted(percent), theirs.worstDay.formatted(percent), isBetter: mine.worstDay >= theirs.worstDay)
        Divider().padding(.leading, 16)
        riskRow("Best day", mine.bestDay.formatted(signed), theirs.bestDay.formatted(signed), isBetter: mine.bestDay >= theirs.bestDay)
      }
      .cardStyle()
    }
  }

  private func riskRow(_ title: LocalizedStringKey, _ mine: String, _ theirs: String, isBetter: Bool) -> some View {
    HStack {
      Text(title).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading)
      VStack(alignment: .trailing, spacing: 2) {
        Text(mine).font(.subheadline.weight(.bold).monospacedDigit()).foregroundStyle(isBetter ? Palette.gain : .primary)
        Text("You").font(.caption2).foregroundStyle(Palette.secondaryText)
      }
      .frame(width: 80, alignment: .trailing)
      VStack(alignment: .trailing, spacing: 2) {
        Text(theirs).font(.subheadline.monospacedDigit())
        Text(shortName).font(.caption2).foregroundStyle(Palette.secondaryText).lineLimit(1)
      }
      .frame(width: 80, alignment: .trailing)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .accessibilityElement(children: .combine)
  }

  // MARK: What made the difference

  @ViewBuilder
  private func contributions(_ matchup: MarketMatchup, window: ClosedRange<Int>) -> some View {
    let all = matchup.contributions(in: window)
    let helped = all.filter { $0.points > 0.0005 }.prefix(3)
    let hurt = all.filter { $0.points < -0.0005 }.suffix(3).reversed()
    if !helped.isEmpty || !hurt.isEmpty {
      VStack(alignment: .leading, spacing: 14) {
        SectionHeader(title: "What Made the Difference", subtitle: "Points each stock added or cost against \(shortName) over \(periodText)")
        VStack(spacing: 0) {
          ForEach(Array(helped) + Array(hurt)) { item in
            NavigationLink {
              StockDetailView(symbol: item.symbol)
            } label: {
              HStack(spacing: 12) {
                TickerBadge(symbol: item.symbol, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                  Text(item.symbol).font(.headline)
                  Text("\(item.stockReturn.formatted(signed)) itself")
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondaryText)
                }
                Spacer()
                Text("\((item.points * 100).formatted(.number.precision(.fractionLength(1)).sign(strategy: .always()))) pts")
                  .font(.headline.monospacedDigit())
                  .foregroundStyle(item.points >= 0 ? Palette.gain : Palette.loss)
                Image(systemName: "chevron.forward")
                  .font(.footnote.weight(.semibold))
                  .foregroundStyle(Palette.secondaryText)
                  .accessibilityHidden(true)
              }
              .padding(.horizontal, 16)
              .padding(.vertical, 12)
              .contentShape(.rect)
              .accessibilityElement(children: .combine)
            }
            .buttonStyle(.plain)
            if item.id != (hurt.last ?? helped.last)?.id {
              Divider().padding(.leading, 64)
            }
          }
        }
        .cardStyle()
      }
    }
  }
}

private struct LongKey: Equatable {
  var needed: Bool
  var benchmark: String
  var holdings: Int
}

extension MarketMatchup {
  /// The matchup for today's holdings against the chosen benchmark, when both have history.
  @MainActor
  static func make(holdings: [Holding], quotes: QuoteStore, benchmark: String) -> MarketMatchup? {
    guard let market = quotes[benchmark] else { return nil }
    let summary = PortfolioSummary(holdings: holdings, quotes: quotes.quotes, baseCurrency: quotes.baseCurrency, convert: quotes.toBase)
    guard summary.hasPositions else { return nil }
    return MarketMatchup(portfolio: summary.history(sessions: 260), benchmark: market, positions: summary.positions)
  }

  /// The same over five years: every owned stock's and the benchmark's long history, loaded once, side by side.
  @MainActor
  static func makeLong(holdings: [Holding], quotes: QuoteStore, benchmark: String) async -> MarketMatchup? {
    let symbols = Set(holdings.filter(\.isOwned).map(\.symbol) + [benchmark])
    let long = await withTaskGroup(of: Quote?.self) { group in
      for symbol in symbols { group.addTask { try? await QuoteService().quote(for: symbol, fiveYears: true) } }
      var result: [String: Quote] = [:]
      for await quote in group { if let quote { result[quote.symbol] = quote } }
      return result
    }
    guard let market = long[benchmark] else { return nil }
    // Today's prices from the live store, the long closes from the five-year request.
    let merged = quotes.quotes.merging(long) { _, history in history }
    let summary = PortfolioSummary(holdings: holdings, quotes: merged, baseCurrency: quotes.baseCurrency, convert: quotes.toBase)
    guard summary.hasPositions else { return nil }
    var matchup = MarketMatchup(portfolio: summary.history(sessions: 1_300), benchmark: market, positions: summary.positions)
    matchup?.benchmarkSymbol = benchmark
    return matchup
  }
}

/// Your line and the benchmark's from the same starting point, the gap shaded between them.
struct MatchupChart: View {
  var points: [MarketMatchup.Point]
  var marketName: String
  /// Just the two lines: no shading, no zero line, a quiet solid market line. For small cards.
  var isCompact = false

  private var isLong: Bool {
    guard let first = points.first?.date, let last = points.last?.date else { return false }
    return last.timeIntervalSince(first) > 400 * 86_400
  }

  var body: some View {
    Chart {
      if !isCompact {
        ForEach(points) { point in
          AreaMark(x: .value("Date", point.date), yStart: .value("Market", point.market * 100), yEnd: .value("You", point.you * 100))
          .foregroundStyle(.white.opacity(0.07))
          .interpolationMethod(.monotone)
        }
      }
      ForEach(points) { point in
        LineMark(x: .value("Date", point.date), y: .value("Change", point.market * 100), series: .value("Series", "market"))
          .foregroundStyle(.white.opacity(isCompact ? 0.45 : 0.75))
          .lineStyle(StrokeStyle(lineWidth: isCompact ? 1.6 : 1.8, lineCap: .round, dash: isCompact ? [] : [4, 4]))
          .interpolationMethod(.monotone)
      }
      ForEach(points) { point in
        LineMark(x: .value("Date", point.date), y: .value("Change", point.you * 100), series: .value("Series", "you"))
          .foregroundStyle(Brand.mint)
          .lineStyle(StrokeStyle(lineWidth: 2.6, lineCap: .round))
          .interpolationMethod(.monotone)
      }
      if !isCompact {
        RuleMark(y: .value("Start", 0))
          .foregroundStyle(.white.opacity(0.2))
      }
    }
    .chartXAxis {
      AxisMarks(values: .automatic(desiredCount: 4)) { _ in
        // Years on long ranges, where every label would otherwise read "Jan 1".
        AxisValueLabel(format: isLong ? .dateTime.year() : .dateTime.month(.abbreviated).day())
          .foregroundStyle(.white.opacity(0.7))
      }
    }
    .chartYAxis {
      AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { value in
        AxisGridLine().foregroundStyle(.white.opacity(0.08))
        AxisValueLabel {
          if let percent = value.as(Double.self) {
            Text("\(percent, format: .number.precision(.fractionLength(0)))%").foregroundStyle(.white.opacity(0.7))
          }
        }
      }
    }
    .accessibilityElement()
    .accessibilityLabel("Your portfolio and \(marketName) from the same start")
    .accessibilityValue(spoken)
  }

  private var spoken: String {
    guard let last = points.last else { return "" }
    let format = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(1)).sign(strategy: .always())
    return String(localized: "You \(last.you.formatted(format)), \(marketName) \(last.market.formatted(format)).")
  }
}

/// The month-by-month bars as an Audio Graph, for VoiceOver.
private struct MonthsDescriptor: AXChartDescriptorRepresentable {
  var months: [MarketMatchup.Month]
  var name: String

  func makeChartDescriptor() -> AXChartDescriptor {
    let values = months.map { $0.difference * 100 }
    let x = AXCategoricalDataAxisDescriptor(title: String(localized: "Month"),
                                            categoryOrder: months.map { $0.start.formatted(.dateTime.month(.wide)) })
    let y = AXNumericDataAxisDescriptor(title: String(localized: "Points ahead of \(name)"),
                                        range: (values.min() ?? 0)...(values.max() ?? 0), gridlinePositions: []) {
      String(localized: "\($0.formatted(.number.precision(.fractionLength(1)))) points")
    }
    let series = AXDataSeriesDescriptor(name: String(localized: "Gap"), isContinuous: false,
                                        dataPoints: zip(months, values).map { .init(x: $0.0.start.formatted(.dateTime.month(.wide)), y: $0.1) })
    return AXChartDescriptor(title: String(localized: "Month by month"), summary: nil, xAxis: x, yAxis: y, additionalAxes: [], series: [series])
  }
}
