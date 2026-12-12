import Charts
import SwiftData
import SwiftUI

/// Everything about the user's portfolio: performance, allocation, dividends, and buying power.
struct PortfolioView: View {
  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @Environment(SubscriptionManager.self) private var subscription
  @Environment(FlockService.self) private var flock
  @Environment(\.modelContext) private var modelContext
  @AppStorage(AlertSettings.cashBalanceKey) private var cash = 0.0
  @State private var period: ChartPeriod = .preset(.day)
  @State private var selectedIndex: Int?
  @State private var allocation: AllocationMode = .holding
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @State private var sort: PositionSort = .value
  @State private var showsCashEditor = false
  /// Nil until the user acts; then it decides, because ended activities linger in the system's list.
  @State private var isFollowingLive: Bool?
  @State private var showsLivePaywall = false
  /// Volatility, drawdown and beta over a year of prices, worked out once per price update, not on every redraw.
  @State private var cachedRisk: PortfolioRisk?
  /// What each ETF in the portfolio holds, for "What You Really Own".
  @State private var fundHoldings: [String: ETFHoldings] = [:]

  /// The summary, kept between redraws: scrubbing the chart redraws on every frame, and rebuilding every position's
  /// history, currency conversion and dividends each time made it stutter. Rebuilt only when what it's made from changes.
  @State private var cachedSummary: (key: HomeSnapshot.Key, summary: PortfolioSummary)?

  private var summary: PortfolioSummary {
    if let cachedSummary, cachedSummary.key == summaryKey { return cachedSummary.summary }
    return freshSummary()
  }

  private func freshSummary() -> PortfolioSummary {
    PortfolioSummary(holdings: holdings, quotes: quotes.quotes, baseCurrency: quotes.baseCurrency, convert: quotes.toBase, intraday: quotes.intraday)
  }

  /// Everything the summary depends on: prices, today's bars, the currency and rates, and each holding's shares and cost.
  private var summaryKey: HomeSnapshot.Key {
    var stamp = holdings.count
    for holding in holdings {
      stamp = stamp &* 31 &+ Int(holding.shares * 1000) &+ Int(holding.averageCost * 100) &+ holding.symbol.hashValue
    }
    return HomeSnapshot.Key(updated: quotes.lastUpdated, intraday: quotes.intraday.values.reduce(0) { $0 + $1.values.count },
                            currency: quotes.baseCurrency, rates: quotes.rates.count, period: .preset(.day), holdings: stamp)
  }

  private func money(_ value: Double) -> String { quotes.formatBase(value) }



  var body: some View {
    let summary = summary
    SmoothLoad(placeholder: PortfolioSkeleton()) {
    ScrollView {
      VStack(alignment: .leading, spacing: 28) {
        if summary.hasPositions {
          WideColumns(spacing: 28) {
            overview(summary)
            followLiveButton(summary)
            positions(summary)
          } trailing: {
            MatchupSummaryCard()
            if let profile = InvestorProfile.make(summary: summary, holdings: holdings, quotes: quotes.quotes, flock: flock.portfolios) {
              InvestorProfileCard(profile: profile)
            }
            allocationSection(summary)
            exposureSection(summary)
            ETFOverlapLink()
            if summary.positions.contains(where: { $0.cost > 0 && $0.value < $0.cost }) {
              TaxLossLink(count: summary.positions.filter { $0.cost > 0 && $0.value < $0.cost }.count)
            }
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
    }
    .background(Palette.canvas)
    .task(id: summaryKey) {
      let key = summaryKey
      cachedSummary = (key, freshSummary())
    }
    .task(id: RiskKey(updated: quotes.lastUpdated, count: holdings.count, currency: quotes.baseCurrency)) {
      cachedRisk = PortfolioRisk.make(summary: summary, benchmark: quotes[Benchmark.symbol])
    }
    .task(id: IntradayKey(isIntraday: period.isIntraday, symbols: holdings.map(\.symbol))) {
      if period.isIntraday { await quotes.keepIntradayFresh(symbols: holdings.map(\.symbol)) }
    }
    #if DEBUG
    // Development only: `-startLive` starts the Live Activity once prices are in, for checking its layouts.
    .task(id: quotes.lastUpdated) {
      guard ProcessInfo.processInfo.arguments.contains("-startLive"), summary.hasPositions, isFollowingLive != true else { return }
      do {
        try PortfolioActivityManager.start(summary, format: quotes.formatBase)
        isFollowingLive = true
      } catch {
        print("LIVEDEBUG", error)
      }
    }
    #endif
    .navigationTitle("Portfolio")
    .navigationBarTitleDisplayMode(.inline)
    .dipwiseSheet(isPresented: $showsCashEditor) {
      CashEditorView(cash: $cash, currency: quotes.baseCurrency)
    }
  }

  // MARK: Overview

  private func overview(_ summary: PortfolioSummary) -> some View {
    TileGrid {
      let percent = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(1)).sign(strategy: .always())
      let dayTint = summary.dayChange >= 0 ? Palette.gain : Palette.loss
      let gainTint = summary.unrealizedGain >= 0 ? Palette.gain : Palette.loss
      let missing = String(localized: "Add what you paid")
      StatTile(title: "Total value", value: money(summary.totalValue), systemImage: "briefcase.fill", tint: Palette.green,
               detail: String(localized: "\(summary.positions.count) positions"))
      StatTile(title: "Today", value: signed(summary.dayChangeAmount),
               systemImage: summary.dayChange >= 0 ? "arrow.up.right" : "arrow.down.right", tint: dayTint,
               detail: summary.dayChange.formatted(percent), detailTint: dayTint)
      StatTile(title: "Unrealized gain", value: summary.costBasis > 0 ? signed(summary.unrealizedGain) : "—",
               systemImage: "plus.forwardslash.minus", tint: summary.costBasis > 0 ? gainTint : Palette.green,
               detail: summary.costBasis > 0 ? String(localized: "Paid \(money(summary.costBasis))") : missing,
               detailTint: summary.costBasis > 0 ? nil : Palette.buy)
      StatTile(title: "Total return", value: summary.totalReturn.map { $0.formatted(percent) } ?? "—",
               systemImage: "chart.line.uptrend.xyaxis", tint: (summary.totalReturn ?? 0) >= 0 ? Palette.green : Palette.loss,
               detail: summary.totalReturn == nil ? missing : String(localized: "Since you bought"),
               detailTint: summary.totalReturn == nil ? Palette.buy : nil)
    }
    .padding(.top, 8)
  }

  private func signed(_ value: Double) -> String { (value >= 0 ? "+" : "") + money(value) }

  // MARK: Performance

  // MARK: Allocation

  private enum AllocationMode: String, CaseIterable, Identifiable {
    case holding = "Holdings"
    case type = "Asset type"
    case country = "Country"
    var id: Self { self }

    var centerCaption: String {
      switch self {
      case .holding: String(localized: "holdings")
      case .type: String(localized: "asset types")
      case .country: String(localized: "countries")
      }
    }
  }

  /// Countries with ETFs opened up where their holdings are known, so a world ETF counts for the US, Japan and the
  /// rest instead of wherever it happens to be listed.
  private func countrySlices(_ summary: PortfolioSummary) -> [PortfolioSummary.Slice] {
    let positions = summary.positions.map { ($0.holding.symbol, $0.weight, $0.quote.assetType.uppercased() == "ETF") }
    // A fund whose holdings aren't known counts for the countries of the index it tracks, never as "Other".
    var known = fundHoldings
    for position in summary.positions where position.quote.assetType.uppercased() == "ETF" && (known[position.holding.symbol]?.countries.isEmpty ?? true) {
      known[position.holding.symbol] = ETFHoldings(symbol: position.holding.symbol, basedOn: nil, asOf: nil, holdings: [],
                                                   countries: Exposure.inferredCountries(name: position.quote.name, symbol: position.holding.symbol))
    }
    return Exposure.countryShares(positions: positions, holdings: known).map { item in
      let name = item.code.isEmpty ? String(localized: "Other") : (Locale.current.localizedString(forRegionCode: item.code) ?? item.code)
      // The code is what people write for long names when space is short: US, UK, UAE…
      let short = item.code == "GB" ? "UK" : item.code == "AE" ? "UAE" : item.code
      return PortfolioSummary.Slice(label: name, value: item.share * summary.totalValue, share: item.share,
                                    shortLabel: short.isEmpty || short == name ? nil : short)
    }
  }

  private func allocationSection(_ summary: PortfolioSummary) -> some View {
    let slices: [PortfolioSummary.Slice] = switch allocation {
    case .holding: summary.allocationByHolding
    case .type: summary.allocationByType
    case .country: countrySlices(summary)
    }
    let palette: [Color] = [Palette.buy, Palette.amber, .teal, .indigo, .pink, .orange, .cyan, .purple, .yellow, .gray]
    return VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Allocation") { InfoButton(topic: .allocation) }
      VStack(spacing: 18) {
        Picker("Group by", selection: $allocation) {
          ForEach(AllocationMode.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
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
              Text(allocation.centerCaption)
                .font(.caption)
                .foregroundStyle(Palette.secondaryText)
            }
          }
          .frame(width: 140, height: 140)

          VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(slices.prefix(6).enumerated()), id: \.element.id) { index, slice in
              HStack(spacing: 8) {
                Circle().fill(palette[index % palette.count]).frame(width: 9, height: 9)
                // The whole name when it fits, else its short form (United States becomes US), and only then smaller
                // type, never cut off.
                ViewThatFits(in: .horizontal) {
                  Text(slice.label).fixedSize()
                  if let short = slice.shortLabel { Text(short).fixedSize() }
                  Text(slice.label).lineLimit(1).minimumScaleFactor(0.7)
                }
                .font(.subheadline.weight(.semibold))
                .accessibilityLabel(slice.label)
                .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 4)
                Text(slice.share, format: .percent.precision(.fractionLength(0)))
                  .font(.subheadline.monospacedDigit())
                  .foregroundStyle(.primary)
              }
            }
          }
        }

        if let biggest = summary.biggestPosition, biggest.weight > 0.35 {
          Label("\(biggest.holding.symbol) is \(biggest.weight.formatted(.percent.precision(.fractionLength(0)))) of your portfolio. Consider whether that concentration fits your plan.", systemImage: "lightbulb.fill")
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
          DividendMonthsChart(months: summary.monthlyDividends, currency: quotes.baseCurrency)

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
      // Something that stays on, so a switch, like Settings: the portfolio on the Lock Screen and in the Dynamic Island.
      let binding = Binding(
        get: { following && subscription.isPro },
        set: { isOn in
          guard subscription.isPro else { showsLivePaywall = true; return }
          Task {
            if !isOn {
              await PortfolioActivityManager.stop()
              isFollowingLive = false
            } else if (try? PortfolioActivityManager.start(summary, format: quotes.formatBase)) != nil {
              isFollowingLive = true
            }
          }
        }
      )
      FollowLiveCard(subtitle: "Your portfolio on the Lock Screen and in the Dynamic Island", isOn: binding,
                     showsProBadge: !subscription.isPro)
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
        .proLocked(!subscription.isPro, message: "See which companies your money is really in with Pro", feature: .exposure)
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
          LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: dynamicTypeSize.isAccessibilitySize ? 2 : 3), spacing: 10) {
            MiniStat(title: "Volatility", value: risk.volatility.formatted(percent))
            MiniStat(title: "Biggest fall", value: risk.maxDrawdown.formatted(percent), color: Palette.loss)
            MiniStat(title: "Worst day", value: risk.worstDay.formatted(.percent.precision(.fractionLength(1))), color: Palette.loss)
            MiniStat(title: "Beta vs S&P 500", value: risk.beta.map { $0.formatted(.number.precision(.fractionLength(2))) } ?? "–")
            MiniStat(title: "If the market fell 20%", value: risk.crashLoss.map { "−" + $0.formatted(.currency(code: quotes.baseCurrency).precision(.fractionLength(0))) } ?? "–", color: Palette.loss)
            // The symbol goes in the caption, so the tile's number reads like every other one.
            if let largest = risk.largest {
              MiniStat(title: "Largest: \(largest.symbol)", value: largest.weight.formatted(percent))
            } else {
              MiniStat(title: "Largest position", value: "–")
            }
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
          // Swipe to delete, like the watchlist; a long press does the same on any device.
          .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button("Delete", systemImage: "trash", role: .destructive) { delete(position.holding) }
          }
          .contextMenu {
            Button("Delete", systemImage: "trash", role: .destructive) { delete(position.holding) }
          }
          if position.id != sorted.last?.id {
            Divider().padding(.leading, 66)
          }
        }
      }
      .cardStyle()
      .swipeActionsContainerIfAvailable()
    }
  }

  /// Removes the stock with its alerts, the same as deleting it from the watchlist.
  private func delete(_ holding: Holding) {
    for alert in holding.alerts ?? [] {
      Task { await flock.withdraw(alert) }
    }
    withAnimation(.smooth) { modelContext.delete(holding) }
    try? modelContext.save()
    SnapshotPublisher.publish(context: modelContext)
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

/// One position, read in two halves: the left is about the stock (its ticker and how it moved today), the right is
/// about the user's money (what it's worth and what it has made in total since they bought). Each figure carries its
/// own small label, so "today" and "total" can't be mixed up.
private struct PositionRow: View {
  var position: PortfolioSummary.Position
  var money: (Double) -> String

  private var signedPercent: FloatingPointFormatStyle<Double>.Percent { .percent.precision(.fractionLength(1)).sign(strategy: .always()) }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      // Side by side when it fits; otherwise the value moves under the ticker, so neither is ever cut off.
      ViewThatFits(in: .horizontal) {
        HStack(alignment: .top, spacing: 12) {
          identity
          Spacer(minLength: 8)
          figures(alignment: .trailing)
        }
        VStack(alignment: .leading, spacing: 8) {
          identity
          figures(alignment: .leading)
            .padding(.leading, 52)
        }
      }
      HStack(spacing: 10) {
        GeometryReader { geometry in
          ZStack(alignment: .leading) {
            Capsule().fill(.quaternary)
            Capsule()
              .fill(Palette.green.opacity(0.75))
              .frame(width: max(4, geometry.size.width * position.weight))
          }
        }
        .frame(height: 4)
        .frame(minWidth: 24)
        Text(verbatim: "\(position.holding.shares.formatted()) × \(position.quote.formatted(position.quote.price)) · \(position.weight.formatted(.percent.precision(.fractionLength(0))))")
          .font(.caption.monospacedDigit())
          .foregroundStyle(Palette.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
          .layoutPriority(1)
      }
      .padding(.leading, 52)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .contentShape(.rect)
    .accessibilityElement(children: .combine)
    .accessibilityValue("\(position.weight.formatted(.percent.precision(.fractionLength(0)))) of portfolio")
  }

  private var identity: some View {
    HStack(alignment: .top, spacing: 12) {
      TickerBadge(symbol: position.holding.symbol, size: 40)
      VStack(alignment: .leading, spacing: 3) {
        Text(position.holding.symbol)
          .font(.headline)
          .fixedSize()
        // Only today's move under the ticker, so it fits on any screen and with any text size.
        figure(label: nil, value: position.quote.change, showsArrow: true)
          .fixedSize()
      }
    }
  }

  private func figures(alignment: HorizontalAlignment) -> some View {
    VStack(alignment: alignment, spacing: 3) {
      Text(money(position.value))
        .font(.headline.monospacedDigit())
      if let total = position.totalReturn {
        figure(label: nil, value: total, amount: position.value - position.value / (1 + total))
      }
    }
    // The numbers never wrap or cut off.
    .fixedSize()
  }

  /// A small gray label and its colored figure: "Today ↗ +1.2%" or "Total +€312 · +8.0%".
  private func figure(label: LocalizedStringKey?, value: Double, amount: Double? = nil, showsArrow: Bool = false) -> some View {
    HStack(spacing: 5) {
      if let label {
        Text(label)
          .foregroundStyle(Palette.secondaryText)
      }
      HStack(spacing: 3) {
        if showsArrow {
          Image(systemName: value >= 0 ? "arrow.up.right" : "arrow.down.right")
            .font(.caption2.weight(.heavy))
            .accessibilityHidden(true)
        }
        if let amount {
          Text((amount >= 0 ? "+" : "") + money(amount) + " · ")
        }
        Text(value, format: signedPercent)
      }
      .fontWeight(.semibold)
      .foregroundStyle(value >= 0 ? Palette.gain : Palette.loss)
    }
    .font(.caption.monospacedDigit())
    .lineLimit(1)
  }
}

private struct CashEditorView: View {
  @Binding var cash: Double
  var currency: String
  @Environment(\.dismiss) private var dismiss
  @State private var draft: Double?

  var body: some View {
    NavigationStack {
      Group {
      Form {
        Group {
        Section {
          TextField("Cash available", value: $draft, format: .currency(code: currency))
            .keyboardType(.decimalPad)
            .keyboardDoneButton()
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
      .dipwiseSheetClose { dismiss() }
      .dipwiseSheetConfirm("Save") {
        cash = max(0, draft ?? 0)
        dismiss()
      }
      .onAppear { draft = cash > 0 ? cash : nil }
      }
      .dipwiseSheetBars()
    }
  }
}

private struct RiskKey: Equatable {
  var updated: Date?
  var count: Int
  var currency: String
}

/// The way into ETF Overlap from the portfolio: one row, like a Settings row, in the app's card.
private struct ETFOverlapLink: View {
  var body: some View {
    NavigationLink(value: HomeScreen.etfOverlap) {
      HStack(spacing: 14) {
        Image(systemName: "circle.lefthalf.filled")
          .font(.title3)
          .foregroundStyle(Palette.buy)
          .frame(width: 30)
        VStack(alignment: .leading, spacing: 2) {
          Text("ETF Overlap")
            .font(.headline)
          Text("How much two ETFs own the same companies")
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
        }
        Spacer(minLength: 8)
        DisclosureChevron()
      }
      .padding(16)
      .contentShape(.rect)
      .cardStyle()
    }
    .buttonStyle(.plain)
  }
}

/// The way into the Tax-Loss Check: a quiet row most of the year, a reminder in November and December.
private struct TaxLossLink: View {
  var count: Int

  private var isYearEnd: Bool { Calendar.current.component(.month, from: .now) >= 11 }

  var body: some View {
    NavigationLink(value: HomeScreen.taxLoss) {
      HStack(spacing: 14) {
        Image(systemName: "doc.text.magnifyingglass")
          .font(.title3)
          .foregroundStyle(isYearEnd ? Palette.amberText : Palette.buy)
          .frame(width: 30)
        VStack(alignment: .leading, spacing: 2) {
          Text("Tax-Loss Check")
            .font(.headline)
          Text(isYearEnd ? "Before the year ends: ^[\(count) position](inflect: true) below what you paid" : "^[\(count) position](inflect: true) below what you paid")
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
        }
        Spacer(minLength: 8)
        DisclosureChevron()
      }
      .padding(16)
      .contentShape(.rect)
      .cardStyle()
    }
    .buttonStyle(.plain)
  }
}
