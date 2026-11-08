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
  @AppStorage("matchup.span") private var span = MarketMatchup.Span.year

  /// Worked out once per price update or benchmark change, not on every redraw.
  @State private var matchup: MarketMatchup?

  var body: some View {
    SmoothLoad(heroHeight: 420) {
    ScrollView {
      VStack(alignment: .leading, spacing: 28) {
        if let matchup {
          let span = matchup.isAvailable(span) ? span : .year
          verdict(matchup, span: span)
          periods(matchup)
          growth(matchup, span: span)
          months(matchup)
          capture(matchup)
          risk(matchup)
          contributions(matchup, span: span)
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
    }
    .onChange(of: quotes.lastUpdated) {
      matchup = MarketMatchup.make(holdings: holdings, quotes: quotes, benchmark: benchmark)
    }
  }

  private var shortName: String {
    benchmarkName.components(separatedBy: " (").first ?? benchmarkName
  }

  private let signed = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(1)).sign(strategy: .always())

  // MARK: Verdict and chart

  private func verdict(_ matchup: MarketMatchup, span: MarketMatchup.Span) -> some View {
    let result = matchup.returns(span)
    let gap = result.you - result.market
    let isAhead = gap >= 0
    return VStack(alignment: .leading, spacing: 16) {
      HStack {
        BenchmarkMenu().tint(Brand.mint)
        Spacer()
      }
      VStack(alignment: .leading, spacing: 4) {
        Text(isAhead ? "Ahead of \(shortName)" : "Behind \(shortName)")
          .font(.title.bold())
        Text("by \(abs(gap * 100).formatted(.number.precision(.fractionLength(1)))) points over \(span.longTitle.lowercased())")
          .font(.headline)
          .foregroundStyle(isAhead ? Palette.buy : Palette.sell)
      }
      HStack(spacing: 10) {
        legendTile(title: "You", value: result.you, color: Brand.mint)
        legendTile(title: shortName, value: result.market, color: .white.opacity(0.82))
      }
      MatchupChart(points: matchup.points(span), marketName: shortName)
        .frame(height: 210)
      Picker("Period", selection: $span) {
        ForEach(MarketMatchup.Span.allCases.filter(matchup.isAvailable)) { Text($0.title).tag($0) }
      }
      .pickerStyle(.segmented)
    }
    .padding(18)
    .heroCardStyle()
    .sensoryFeedback(.selection, trigger: span)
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

  private func growth(_ matchup: MarketMatchup, span: MarketMatchup.Span) -> some View {
    let amount = 10_000.0
    let result = matchup.growth(of: amount, span)
    return VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "If You'd Put In \(quotes.formatBase(amount))", subtitle: "\(span.longTitle) ago, in your mix or in \(shortName)")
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
  private func contributions(_ matchup: MarketMatchup, span: MarketMatchup.Span) -> some View {
    let all = matchup.contributions(span)
    let helped = all.filter { $0.points > 0.0005 }.prefix(3)
    let hurt = all.filter { $0.points < -0.0005 }.suffix(3).reversed()
    if !helped.isEmpty || !hurt.isEmpty {
      VStack(alignment: .leading, spacing: 14) {
        SectionHeader(title: "What Made the Difference", subtitle: "Points each stock added or cost against \(shortName), \(span.longTitle.lowercased())")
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

extension MarketMatchup {
  /// The matchup for today's holdings against the chosen benchmark, when both have history.
  @MainActor
  static func make(holdings: [Holding], quotes: QuoteStore, benchmark: String) -> MarketMatchup? {
    guard let market = quotes[benchmark] else { return nil }
    let summary = PortfolioSummary(holdings: holdings, quotes: quotes.quotes, baseCurrency: quotes.baseCurrency, convert: quotes.toBase)
    guard summary.hasPositions else { return nil }
    return MarketMatchup(portfolio: summary.history(sessions: 260), benchmark: market, positions: summary.positions)
  }
}

/// Your line and the benchmark's from the same starting point, the gap shaded between them.
struct MatchupChart: View {
  var points: [MarketMatchup.Point]
  var marketName: String
  /// Just the two lines: no shading, no zero line, a quiet solid market line. For small cards.
  var isCompact = false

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
        AxisValueLabel(format: .dateTime.month(.abbreviated).day())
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
