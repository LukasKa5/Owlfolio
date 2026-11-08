import Charts
import SwiftData
import SwiftUI

/// Everything about the user's portfolio: performance, allocation, dividends, and buying power.
struct PortfolioView: View {
  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @Environment(SubscriptionManager.self) private var subscription
  @Environment(FlockService.self) private var flock
  @AppStorage(AlertSettings.cashBalanceKey) private var cash = 0.0
  @State private var period: ChartPeriod = .preset(.day)
  @State private var selectedIndex: Int?
  @State private var allocation: AllocationMode = .holding
  @State private var sort: PositionSort = .value
  @State private var showsCashEditor = false
  /// Nil until the user acts; then it decides, because ended activities linger in the system's list.
  @State private var isFollowingLive: Bool?
  @State private var showsLivePaywall = false
  /// Volatility, drawdown and beta over a year of prices, worked out once per price update, not on every redraw.
  @State private var cachedRisk: PortfolioRisk?
  /// What each ETF in the portfolio holds, for "What You Really Own".
  @State private var fundHoldings: [String: ETFHoldings] = [:]
  @AppStorage(BenchmarkChoice.symbolKey) private var benchmark = Benchmark.symbol
  @AppStorage(BenchmarkChoice.nameKey) private var benchmarkName = "S&P 500 (SPY)"

  private var summary: PortfolioSummary {
    PortfolioSummary(holdings: holdings, quotes: quotes.quotes, baseCurrency: quotes.baseCurrency, convert: quotes.toBase, intraday: quotes.intraday)
  }

  private func money(_ value: Double) -> String { quotes.formatBase(value) }

  /// The anonymous members whose mix is most like yours: how alike, and how their mix did. Tap one for the full
  /// side-by-side, with what they own that you don't.
  @ViewBuilder
  private var twinsSection: some View {
    let twins = flock.twins(holdings: holdings, quotes: quotes.quotes)
    if !twins.isEmpty {
      VStack(alignment: .leading, spacing: 14) {
        SectionHeader(title: "Portfolio Twins", subtitle: "Investors whose mix is most like yours") {
          if !subscription.isPro { ProBadge() }
        }
        VStack(spacing: 0) {
          ForEach(twins, id: \.theirs.installID) { twin in
            NavigationLink {
              InvestorView(id: twin.theirs.installID)
            } label: {
              TwinRow(comparison: twin)
            }
            .buttonStyle(.plain)
            if twin.theirs.installID != twins.last?.theirs.installID {
              Divider().padding(.leading, 72)
            }
          }
        }
        .cardStyle()
        .proLocked(!subscription.isPro, message: "See who invests like you with Pro", feature: .investors)
      }
    }
  }

  var body: some View {
    let summary = summary
    ScrollView {
      VStack(alignment: .leading, spacing: 28) {
        if summary.hasPositions {
          WideColumns(spacing: 28) {
            overview(summary)
            followLiveButton(summary)
            positions(summary)
          } trailing: {
            performance(summary)
            if let profile = InvestorProfile.make(summary: summary, holdings: holdings, quotes: quotes.quotes, flock: flock.portfolios) {
              InvestorProfileCard(profile: profile)
            }
            twinsSection
            allocationSection(summary)
            exposureSection(summary)
            riskSection(summary)
            dividends(summary)
            buyingPower(summary)
          }
        } else {
          ContentUnavailableView(
            "No Positions Yet",
            systemImage: "chart.pie",
            description: Text("Add the number of shares you own on any stock to see your portfolio, dividends, and allocation.")
          )
          .padding(.top, 60)
        }
        DisclaimerFooter(lastUpdated: quotes.lastUpdated)
      }
      .padding(.horizontal, 20)
      .padding(.bottom, 32)
      .dipwiseContentWidth()
    }
    .background(Palette.canvas)
    .task(id: RiskKey(updated: quotes.lastUpdated, count: holdings.count, currency: quotes.baseCurrency)) {
      cachedRisk = PortfolioRisk.make(summary: summary, benchmark: quotes[Benchmark.symbol])
    }
    .task(id: period) {
      // The benchmark's bars too, so the one-day comparison has something to compare with.
      if period.isIntraday { await quotes.loadIntraday(symbols: holdings.map(\.symbol) + [benchmark]) }
    }
    .navigationTitle("Portfolio")
    .navigationBarTitleDisplayMode(.inline)
    .dipwiseSheet(isPresented: $showsCashEditor) {
      CashEditorView(cash: $cash, currency: quotes.baseCurrency)
        .presentationDetents([.height(260)])
    }
  }

  // MARK: Overview

  private func overview(_ summary: PortfolioSummary) -> some View {
    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
      StatTile(title: "Total value", value: money(summary.totalValue), systemImage: "briefcase.fill", tint: Palette.green)
      StatTile(title: "Today", value: signed(summary.dayChangeAmount) + " (\(summary.dayChange.formatted(.percent.precision(.fractionLength(1)))))",
               systemImage: summary.dayChange >= 0 ? "arrow.up.right" : "arrow.down.right", tint: summary.dayChange >= 0 ? Palette.green : Palette.loss)
      StatTile(title: "Unrealized gain", value: summary.costBasis > 0 ? signed(summary.unrealizedGain) : "Add costs", systemImage: "plus.forwardslash.minus", tint: summary.unrealizedGain >= 0 ? Palette.green : Palette.loss)
      StatTile(title: "Total return", value: summary.totalReturn.map { $0.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())) } ?? "—", systemImage: "chart.line.uptrend.xyaxis", tint: Palette.green)
    }
    .padding(.top, 8)
  }

  private func signed(_ value: Double) -> String { (value >= 0 ? "+" : "") + money(value) }

  // MARK: Performance

  private func performance(_ summary: PortfolioSummary) -> some View {
    let history = summary.history(period: period)
    let selected = selectedIndex.flatMap { history.values.indices.contains($0) ? $0 : nil }
    return VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Performance", subtitle: "Value of today's positions over time")
      VStack(alignment: .leading, spacing: 12) {
        HStack(alignment: .firstTextBaseline) {
          if let selected {
            Text(money(history.values[selected]))
              .font(.title2.bold().monospacedDigit())
            Text(history.dates.indices.contains(selected) ? history.dates[selected].formatted(date: .abbreviated, time: .omitted) : "")
              .font(.subheadline)
              .foregroundStyle(Palette.secondaryText)
          } else if let first = history.values.first, let last = history.values.last, first > 0 {
            ChangeBadge(change: last / first - 1, caption: period.isCustom ? "in period" : "over \(period.title)", positiveColor: Palette.gain, negativeColor: Palette.loss)
          }
        }
        .frame(height: 30, alignment: .leading)
        InteractiveChart(values: history.values, dates: history.dates, showsOwl: true, owlSize: 40, selectedIndex: $selectedIndex)
          .frame(height: 200)
        PeriodPicker(period: $period, presets: [.day, .week, .month, .threeMonths, .year], earliest: summary.earliestDate)
        VStack(alignment: .leading, spacing: 10) {
          HStack {
            Text("Compare")
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(.white.opacity(0.8))
            Spacer()
            BenchmarkMenu()
              .tint(Brand.mint)
          }
          if let comparison = marketComparison(history) {
            MarketComparisonRow(comparison: comparison, name: benchmarkName)
            ComparisonChart(portfolio: history, benchmark: quotes[benchmark], benchmarkIntraday: period.isIntraday ? quotes.intraday[benchmark] : nil)
              .frame(height: 90)
          } else {
            Text("Loading \(benchmarkName)…")
              .font(.caption)
              .foregroundStyle(.white.opacity(0.8))
          }
        }
        .proLocked(!subscription.isPro, message: "Compare your portfolio with any ETF, index, or stock with Pro", feature: .compare)
        .task(id: benchmark) { await quotes.refresh(symbols: [benchmark]) }
      }
      .padding(18)
      .heroCardStyle()
    }
  }

  /// The portfolio's change over the shown period next to the chosen benchmark's over the same days.
  private func marketComparison(_ history: (values: [Double], dates: [Date])) -> MarketComparison? {
    guard let first = history.values.first, first > 0, let last = history.values.last,
          let start = history.dates.first, let end = history.dates.last,
          let market = quotes[benchmark], market.closes.count == market.dates.count else { return nil }
    // One day: the session's own moves, since daily closes give only one point.
    if period.isIntraday {
      if let bars = quotes.intraday[benchmark], let open = bars.values.first, open > 0, let close = bars.values.last {
        return MarketComparison(portfolio: last / first - 1, market: close / open - 1)
      }
      return MarketComparison(portfolio: last / first - 1, market: market.change)
    }
    let calendar = Calendar.current
    guard let from = market.dates.firstIndex(where: { calendar.startOfDay(for: $0) >= calendar.startOfDay(for: start) }),
          let to = market.dates.lastIndex(where: { calendar.startOfDay(for: $0) <= calendar.startOfDay(for: end) }),
          to > from, market.closes[from] > 0 else { return nil }
    return MarketComparison(portfolio: last / first - 1, market: market.closes[to] / market.closes[from] - 1)
  }

  // MARK: Allocation

  private enum AllocationMode: String, CaseIterable, Identifiable {
    case holding = "Holdings"
    case type = "Asset type"
    case currency = "Currency"
    var id: Self { self }
  }

  private func allocationSection(_ summary: PortfolioSummary) -> some View {
    let slices: [PortfolioSummary.Slice] = switch allocation {
    case .holding: summary.allocationByHolding
    case .type: summary.allocationByType
    case .currency: summary.allocationByCurrency
    }
    let palette: [Color] = [Palette.buy, Palette.amber, .teal, .indigo, .pink, .orange, .cyan, .purple, .yellow, .gray]
    return VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Allocation") { InfoButton(topic: .allocation) }
      VStack(spacing: 18) {
        Picker("Group by", selection: $allocation) {
          ForEach(AllocationMode.allCases) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)

        HStack(spacing: 20) {
          Chart(Array(slices.enumerated()), id: \.element.id) { index, slice in
            SectorMark(angle: .value("Value", slice.value), innerRadius: .ratio(0.62), angularInset: 1.5)
              .foregroundStyle(palette[index % palette.count])
              .cornerRadius(3)
          }
          .chartBackground { _ in
            VStack(spacing: 0) {
              Text("\(slices.count)")
                .font(.title2.bold())
              Text(allocation.rawValue.lowercased())
                .font(.caption2)
                .foregroundStyle(Palette.secondaryText)
            }
          }
          .frame(width: 140, height: 140)

          VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(slices.prefix(6).enumerated()), id: \.element.id) { index, slice in
              HStack(spacing: 8) {
                Circle().fill(palette[index % palette.count]).frame(width: 9, height: 9)
                Text(slice.label)
                  .font(.subheadline.weight(.semibold))
                  .lineLimit(1)
                Spacer(minLength: 4)
                Text(slice.share, format: .percent.precision(.fractionLength(0)))
                  .font(.subheadline.monospacedDigit())
                  .foregroundStyle(Palette.secondaryText)
              }
            }
          }
        }

        if let biggest = summary.biggestPosition, biggest.weight > 0.35 {
          Label("\(biggest.holding.symbol) is \(biggest.weight.formatted(.percent.precision(.fractionLength(0)))) of your portfolio. Consider whether that concentration fits your plan.", systemImage: "exclamationmark.triangle.fill")
            .font(.footnote)
            .foregroundStyle(Palette.amberText)
        }
      }
      .padding(18)
      .cardStyle()
    }
  }

  // MARK: Dividends

  private func dividends(_ summary: PortfolioSummary) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Dividends", subtitle: "Projected from the last twelve months") {
        HStack(spacing: 4) {
          if !subscription.isPro { ProBadge() }
          InfoButton(topic: .dividends)
        }
      }
      IncomeGoalCard(currentPerMonth: summary.annualDividendIncome / 12, currency: quotes.baseCurrency)
      VStack(alignment: .leading, spacing: 18) {
        HStack(spacing: 12) {
          DividendFigure(title: "Per year", value: money(summary.annualDividendIncome))
          DividendFigure(title: "Per month", value: money(summary.annualDividendIncome / 12))
          DividendFigure(title: "Yield", value: summary.dividendYield.formatted(.percent.precision(.fractionLength(2))))
          if let yieldOnCost = summary.yieldOnCost {
            DividendFigure(title: "On cost", value: yieldOnCost.formatted(.percent.precision(.fractionLength(2))))
          }
        }

        VStack(alignment: .leading, spacing: 18) {
          Chart(summary.monthlyDividends, id: \.month) { item in
            BarMark(x: .value("Month", item.month, unit: .month), y: .value("Income", item.amount))
              .foregroundStyle(Palette.amberText)
              .cornerRadius(4)
          }
          .chartXAxis {
            AxisMarks(values: .stride(by: .month)) { _ in
              AxisValueLabel(format: .dateTime.month(.narrow))
            }
          }
          .chartYAxis {
            AxisMarks(position: .leading) { value in
              AxisGridLine()
              AxisValueLabel {
                if let amount = value.as(Double.self) {
                  Text(amount, format: .currency(code: quotes.baseCurrency).precision(.fractionLength(0)))
                }
              }
            }
          }
          .frame(height: 150)
          .accessibilityLabel("Expected dividend income for the next twelve months")

          let upcoming = summary.upcomingPayments.prefix(5)
          if upcoming.isEmpty {
            Text("None of your positions paid dividends in the last year.")
              .font(.subheadline)
              .foregroundStyle(Palette.secondaryText)
          } else {
            VStack(spacing: 10) {
              ForEach(Array(upcoming)) { payment in
                HStack {
                  HStack {
                    TickerBadge(symbol: payment.symbol, size: 30)
                    Text(payment.symbol)
                      .font(.subheadline.weight(.semibold))
                  }
                  .opensStock(payment.symbol)
                  Spacer()
                  Text(payment.date, format: .dateTime.day().month(.abbreviated))
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondaryText)
                  Text(money(payment.amount))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .frame(minWidth: 80, alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
              }
            }
          }
        }
        .proLocked(!subscription.isPro, message: "See your dividend calendar and monthly income", feature: .dividends)
      }
      .padding(18)
      .cardStyle()
    }
  }

  // MARK: Live

  @ViewBuilder
  private func followLiveButton(_ summary: PortfolioSummary) -> some View {
    if ZoneActivityManager.isEnabled {
      let following = isFollowingLive ?? PortfolioActivityManager.isFollowing
      Button {
        guard subscription.isPro else { showsLivePaywall = true; return }
        Task {
          if following {
            await PortfolioActivityManager.stop()
            isFollowingLive = false
          } else if (try? PortfolioActivityManager.start(summary, format: quotes.formatBase)) != nil {
            isFollowingLive = true
          }
        }
      } label: {
        HStack(spacing: 8) {
          Label(following ? "Stop Following Live" : "Follow Portfolio Live", systemImage: following ? "stop.circle" : "dot.radiowaves.left.and.right")
            .font(.subheadline.weight(.semibold))
          if !subscription.isPro { ProBadge() }
        }
        .frame(maxWidth: .infinity, minHeight: 44)
      }
      .buttonStyle(.bordered)
      .tint(Palette.buy)
      .dipwiseSheet(isPresented: $showsLivePaywall) { PaywallView() }
    }
  }

  // MARK: What you really own

  private func exposure(_ summary: PortfolioSummary) -> Exposure? {
    Exposure.make(positions: summary.positions.map { ($0.holding.symbol, $0.quote.name, $0.weight, $0.quote.assetType.uppercased() == "ETF") },
                  holdings: fundHoldings)
  }

  @ViewBuilder
  private func exposureSection(_ summary: PortfolioSummary) -> some View {
    let funds = summary.positions.filter { $0.quote.assetType.uppercased() == "ETF" }.map(\.holding.symbol)
    if !funds.isEmpty {
      VStack(alignment: .leading, spacing: 14) {
        SectionHeader(title: "What You Really Own", subtitle: "Your ETFs opened up, added to your own stocks") {
          if !subscription.isPro { ProBadge() }
        }
        Group {
          if let exposure = exposure(summary) {
            ExposureCard(exposure: exposure)
          } else {
            HStack {
              ProgressView()
              Text("Opening up your ETFs…").font(.subheadline).foregroundStyle(Palette.secondaryText)
            }
            .frame(maxWidth: .infinity, minHeight: 80)
            .padding(18)
            .cardStyle()
          }
        }
        .proLocked(!subscription.isPro, message: "See which companies and countries your money is really in with Pro", feature: .exposure)
      }
      .task(id: funds) {
        for symbol in funds where fundHoldings[symbol] == nil {
          if let loaded = await QuoteService().holdings(for: symbol) { fundHoldings[symbol] = loaded }
        }
      }
    }
  }

  // MARK: Risk

  @ViewBuilder
  private func riskSection(_ summary: PortfolioSummary) -> some View {
    if let risk = cachedRisk {
      let percent = FloatingPointFormatStyle<Double>.Percent().precision(.fractionLength(0))
      VStack(alignment: .leading, spacing: 14) {
        SectionHeader(title: "Risk", subtitle: "How your portfolio behaved over the past year") {
          if !subscription.isPro { ProBadge() }
          InfoButton(topic: .risk)
        }
        VStack(alignment: .leading, spacing: 14) {
          LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            MiniStat(title: "Volatility", value: risk.volatility.formatted(percent))
            MiniStat(title: "Biggest fall", value: risk.maxDrawdown.formatted(percent), color: Palette.loss)
            MiniStat(title: "Worst day", value: risk.worstDay.formatted(.percent.precision(.fractionLength(1))), color: Palette.loss)
            MiniStat(title: "Beta vs S&P 500", value: risk.beta.map { $0.formatted(.number.precision(.fractionLength(2))) } ?? "–")
            MiniStat(title: "If the market fell 20%", value: risk.crashLoss.map { "−" + quotes.formatBase($0) } ?? "–", color: Palette.loss)
            MiniStat(title: "Largest position", value: risk.largest.map { "\($0.symbol) \($0.weight.formatted(percent))" } ?? "–")
          }
          Text(risk.verdict)
            .font(.subheadline)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .cardStyle()
        .proLocked(!subscription.isPro, message: "See how risky your portfolio really is with Pro", feature: .risk)
        .task { await quotes.refresh(symbols: [Benchmark.symbol]) }
      }
    }
  }

  // MARK: Positions

  private enum PositionSort: String, CaseIterable, Identifiable {
    case value = "Value"
    case today = "Today"
    case total = "Return"
    var id: Self { self }
  }

  private func positions(_ summary: PortfolioSummary) -> some View {
    let sorted = summary.positions.sorted { lhs, rhs in
      switch sort {
      case .value: lhs.value > rhs.value
      case .today: lhs.quote.change > rhs.quote.change
      case .total: (lhs.totalReturn ?? -.infinity) > (rhs.totalReturn ?? -.infinity)
      }
    }
    return VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Positions") {
        Picker("Sort", selection: $sort) {
          ForEach(PositionSort.allCases) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.menu)
      }
      VStack(spacing: 0) {
        ForEach(sorted) { position in
          NavigationLink(value: position.holding.symbol) {
            PositionRow(position: position, money: money)
          }
          .buttonStyle(.plain)
          if position.id != sorted.last?.id {
            Divider().padding(.leading, 66)
          }
        }
      }
      .cardStyle()
    }
  }

  // MARK: Buying power

  private func buyingPower(_ summary: PortfolioSummary) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Buying Power", subtitle: "Cash ready for your buy zones") {
        HStack(spacing: 4) {
          InfoButton(topic: .buyingPower)
          Button("Edit") { showsCashEditor = true }
            .font(.subheadline.weight(.semibold))
        }
      }
      VStack(alignment: .leading, spacing: 12) {
        HStack {
          VStack(alignment: .leading, spacing: 4) {
            Text("Cash").font(.caption).foregroundStyle(Palette.secondaryText)
            Text(money(cash)).font(.title3.bold().monospacedDigit())
          }
          Spacer()
          VStack(alignment: .trailing, spacing: 4) {
            Text("Planned in buy alerts").font(.caption).foregroundStyle(Palette.secondaryText)
            Text(money(summary.plannedBuys)).font(.title3.bold().monospacedDigit()).foregroundStyle(Palette.buy)
          }
        }
        if summary.plannedBuys > 0 {
          ProgressView(value: min(cash, summary.plannedBuys), total: max(summary.plannedBuys, 1))
            .tint(cash >= summary.plannedBuys ? Palette.green : Palette.amber)
          Text(cash >= summary.plannedBuys
               ? "You have enough cash for every planned buy."
               : "You're \(money(summary.plannedBuys - cash)) short of funding every planned buy.")
            .font(.footnote)
            .foregroundStyle(Palette.secondaryText)
        } else {
          Text("Add a budget to a buy zone to plan how much you'll invest when it triggers.")
            .font(.footnote)
            .foregroundStyle(Palette.secondaryText)
        }
      }
      .padding(18)
      .cardStyle()
    }
  }
}

private struct DividendFigure: View {
  var title: LocalizedStringKey
  var value: String

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(value)
        .font(.headline.monospacedDigit())
        .lineLimit(1)
        .dipwiseScale(0.5)
      Text(title)
        .font(.caption)
        .foregroundStyle(Palette.secondaryText)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}

private struct PositionRow: View {
  var position: PortfolioSummary.Position
  var money: (Double) -> String

  var body: some View {
    VStack(spacing: 8) {
      HStack(spacing: 12) {
        TickerBadge(symbol: position.holding.symbol, size: 40)
        VStack(alignment: .leading, spacing: 2) {
          Text(position.holding.symbol).font(.headline)
          Text("\(position.holding.shares.formatted()) × \(position.quote.formatted(position.quote.price))")
            .font(.caption)
            .foregroundStyle(Palette.secondaryText)
        }
        Spacer()
        VStack(alignment: .trailing, spacing: 2) {
          Text(money(position.value)).font(.headline.monospacedDigit())
          HStack(spacing: 8) {
            ChangeBadge(change: position.quote.change).font(.caption)
            if let total = position.totalReturn {
              Text(total, format: .percent.precision(.fractionLength(1)).sign(strategy: .always()))
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(total >= 0 ? Palette.green : Palette.loss)
            }
          }
        }
      }
      GeometryReader { geometry in
        Capsule()
          .fill(Palette.green.opacity(0.7))
          .frame(width: max(4, geometry.size.width * position.weight), height: 4)
      }
      .frame(height: 4)
      .padding(.leading, 52)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .contentShape(.rect)
    .accessibilityElement(children: .combine)
    .accessibilityValue("\(position.weight.formatted(.percent.precision(.fractionLength(0)))) of portfolio")
  }
}

private struct CashEditorView: View {
  @Binding var cash: Double
  var currency: String
  @Environment(\.dismiss) private var dismiss
  @State private var draft: Double?

  var body: some View {
    NavigationStack {
      Form {
        Group {
        Section {
          TextField("Cash available", value: $draft, format: .currency(code: currency))
            .keyboardType(.decimalPad)
            .font(.title2.bold())
        } footer: {
          Text("The cash you keep ready at your broker for buying dips.")
        }
        }
        .dipwiseRows()
      }
      .dipwiseListStyle()
      .navigationTitle("Cash")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save") {
            cash = max(0, draft ?? 0)
            dismiss()
          }
        }
      }
      .onAppear { draft = cash > 0 ? cash : nil }
    }
  }
}

/// How the portfolio did against a benchmark over the same days.
struct MarketComparison {
  var portfolio: Double
  var market: Double

  var difference: Double { portfolio - market }
}

/// "You +8.2% · S&P 500 +5.1%", and whether the portfolio is ahead.
private struct MarketComparisonRow: View {
  var comparison: MarketComparison
  var name: String

  var body: some View {
    let isAhead = comparison.difference >= 0
    // Within a twentieth of a point it's a tie, not "behind by -0.0%".
    let isEven = abs(comparison.difference) < 0.0005
    HStack(spacing: 12) {
      Image(systemName: isEven ? "equal" : (isAhead ? "trophy.fill" : "tortoise.fill"))
        .font(.headline)
        .foregroundStyle(isAhead ? Palette.amber : .white.opacity(0.82))
        .frame(width: 36, height: 36)
        .background(.white.opacity(0.1), in: .circle)
      VStack(alignment: .leading, spacing: 2) {
        Text(isEven ? "In line with \(name)" : (isAhead ? "Ahead of \(name)" : "Behind \(name)"))
          .font(.subheadline.weight(.semibold))
        Text("You \(comparison.portfolio.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always()))) · \(name) \(comparison.market.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())))")
          .font(.caption.monospacedDigit())
          .foregroundStyle(.white.opacity(0.8))
      }
      Spacer(minLength: 4)
      Text(isEven ? "±0.0%" : comparison.difference.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())))
        .font(.headline.monospacedDigit())
        .foregroundStyle(isEven ? AnyShapeStyle(.white.opacity(0.82)) : AnyShapeStyle(isAhead ? Palette.buy : Palette.sell))
    }
    .padding(12)
    .background(.white.opacity(0.08), in: .rect(cornerRadius: 16, style: .continuous))
    .accessibilityElement(children: .combine)
  }
}

/// The portfolio and the benchmark over the same days, both starting at zero, so the gap between them reads at a glance.
private struct ComparisonChart: View {
  var portfolio: (values: [Double], dates: [Date])
  var benchmark: Quote?
  var benchmarkIntraday: IntradaySeries?

  private struct Point: Identifiable {
    var date: Date
    var change: Double
    var series: String
    var id: String { "\(series)-\(date.timeIntervalSince1970)" }
  }

  var body: some View {
    let points = self.points
    Chart(points) { point in
      LineMark(x: .value("Date", point.date), y: .value("Change", point.change), series: .value("Series", point.series))
        .foregroundStyle(point.series == "you" ? Brand.mint : .white.opacity(0.82))
        .lineStyle(StrokeStyle(lineWidth: point.series == "you" ? 2.5 : 1.8, lineCap: .round, dash: point.series == "you" ? [] : [4, 4]))
        .interpolationMethod(.monotone)
    }
    .chartXAxis(.hidden)
    .chartYAxis(.hidden)
    .accessibilityLabel("Your portfolio and the benchmark over the same period")
    .accessibilityValue(spokenResult(points))
  }

  /// "You +4.2%, the benchmark +2.9%." What the two lines come to, for VoiceOver.
  private func spokenResult(_ points: [Point]) -> String {
    let format = FloatingPointFormatStyle<Double>.Percent().precision(.fractionLength(1)).sign(strategy: .always())
    guard let you = points.last(where: { $0.series == "you" })?.change else { return "" }
    guard let market = points.last(where: { $0.series == "benchmark" })?.change else {
      return String(localized: "You \(you.formatted(format)).")
    }
    return String(localized: "You \(you.formatted(format)), the benchmark \(market.formatted(format)).")
  }

  private var points: [Point] {
    guard let first = portfolio.values.first, first > 0, let start = portfolio.dates.first else { return [] }
    var result = zip(portfolio.dates, portfolio.values).map { Point(date: $0, change: $1 / first - 1, series: "you") }
    if let bars = benchmarkIntraday, let open = bars.values.first, open > 0 {
      result += zip(bars.dates, bars.values).map { Point(date: $0, change: $1 / open - 1, series: "benchmark") }
      return result
    }
    if let benchmark, benchmark.closes.count == benchmark.dates.count,
       let from = benchmark.dates.firstIndex(where: { $0 >= Calendar.current.startOfDay(for: start) }), benchmark.closes[from] > 0 {
      let base = benchmark.closes[from]
      result += benchmark.dates[from...].indices.map { Point(date: benchmark.dates[$0], change: benchmark.closes[$0] / base - 1, series: "benchmark") }
    }
    return result
  }
}

private struct RiskKey: Equatable {
  var updated: Date?
  var count: Int
  var currency: String
}

/// One portfolio twin: their owl, how alike you are, and how their mix did over a year.
private struct TwinRow: View {
  var comparison: PortfolioComparison

  var body: some View {
    let theirs = comparison.theirs
    HStack(spacing: 14) {
      InvestorAvatar(investor: FlockInvestor(portfolio: theirs, moves: []), size: 42)
      VStack(alignment: .leading, spacing: 2) {
        Text(theirs.nickname)
          .font(.headline)
        Text("\(comparison.overlap.formatted(.percent.precision(.fractionLength(0)))) alike · \(comparison.onlyTheirs.count) stocks you don't own")
          .font(.subheadline)
          .foregroundStyle(Palette.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 8)
      if let yearReturn = theirs.yearReturn {
        VStack(alignment: .trailing, spacing: 2) {
          Text(yearReturn, format: .percent.precision(.fractionLength(1)).sign(strategy: .always()))
            .font(.headline.monospacedDigit())
            .foregroundStyle(yearReturn >= 0 ? Palette.gain : Palette.loss)
          Text("12 months")
            .font(.caption)
            .foregroundStyle(Palette.secondaryText)
        }
      }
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
}
