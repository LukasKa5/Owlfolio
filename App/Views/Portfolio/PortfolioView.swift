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
  @State private var allocation: AllocationMode = Self.startAllocation
  /// Where the finger is on the donut, as a value along it, so every slice can be read, even the smallest.
  @State private var allocationAngle: Double?
  /// The slice picked from the list, for people who'd rather tap than drag.
  @State private var allocationPick: String?
  /// The legend row under the pointer on Mac and iPad, previewed in the donut until the pointer leaves.
  @State private var allocationHover: String?
  /// How far the market falls in the Risk card's crash test.
  @State private var crashFall = 0.2
  @State private var showsAllSlices = false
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
  /// Bumped when stock profiles arrive, so the sector and country breakdowns redraw with them.
  @State private var profilesVersion = 0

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
    SmoothLoad(placeholder: PortfolioSkeleton(
      tiles: 4 + (summary.realizedGain == nil ? 0 : 1) + (summary.moneyWeighted == nil ? 0 : 1),
      showsFollowLive: ZoneActivityManager.isEnabled,
      positions: max(1, min(summary.positions.count, 6))
    )) {
    ScrollViewReader { proxy in
    ScrollView {
      VStack(alignment: .leading, spacing: 28) {
        if summary.hasPositions {
          WideColumns(spacing: 28) {
            overview(summary).id("overview")
            followLiveButton(summary)
            positions(summary)
          } trailing: {
            MatchupSummaryCard()
            if let profile = InvestorProfile.make(summary: summary, holdings: holdings, quotes: quotes.quotes, flock: flock.portfolios) {
              InvestorProfileCard(profile: profile)
            }
            allocationSection(summary).id("allocation")
              // Every stock's sector and home country from the quote server, for stocks the built-in table doesn't know.
              .task(id: summary.positions.map(\.holding.symbol)) {
                let stocks = summary.positions.filter { $0.quote.assetType.uppercased() != "ETF" }.map(\.holding.symbol)
                if await StockProfiles.load(stocks) { profilesVersion += 1 }
              }
            exposureSection(summary)
            ETFOverlapLink()
            TaxLossLink(count: summary.positions.filter { $0.cost > 0 && $0.value < $0.cost }.count)
            riskSection(summary).id("risk")
            dividends(summary).id("dividends")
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
    #if DEBUG
    // Development only: `-scrollToSection allocation` scrolls there once loaded, for checking and screenshots.
    .task {
      let arguments = ProcessInfo.processInfo.arguments
      guard let index = arguments.firstIndex(of: "-scrollToSection"), arguments.indices.contains(index + 1) else { return }
      try? await Task.sleep(for: .seconds(2.5))
      proxy.scrollTo(arguments[index + 1], anchor: .top)
    }
    #endif
    }
    }
    .background(Palette.canvas)
    .task(id: summaryKey) {
      let key = summaryKey
      cachedSummary = (key, freshSummary())
    }
    #if DEBUG
    // Development only: `-allocation sector` opens on that grouping; `-cycleAllocation` switches through every grouping,
    // picking a slice on the way, to check switching never crashes.
    .task {
      let arguments = ProcessInfo.processInfo.arguments
      guard arguments.contains("-cycleAllocation") else { return }
      for round in 0..<12 {
        try? await Task.sleep(for: .milliseconds(700))
        allocationPick = summary.allocationByHolding.first?.label
        allocationAngle = round.isMultiple(of: 2) ? summary.totalValue * 0.5 : nil
        try? await Task.sleep(for: .milliseconds(300))
        withAnimation(.smooth) { allocation = AllocationMode.allCases[(round + 1) % AllocationMode.allCases.count] }
        print("ALLOCATION switched to \(allocation.rawValue)")
      }
    }
    #endif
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
      // From the transactions: what sells locked in, and how the money did with its timing counted.
      if let realized = summary.realizedGain {
        StatTile(title: "Realized gain", value: signed(realized), systemImage: "checkmark.seal.fill",
                 tint: realized >= 0 ? Palette.gain : Palette.loss,
                 detail: summary.feesPaid > 0 ? String(localized: "After \(money(summary.feesPaid)) in fees") : String(localized: "From your sells"))
      }
      if let money = summary.moneyWeighted {
        StatTile(title: "Money-weighted", value: money.rate.formatted(percent), systemImage: "clock.arrow.circlepath",
                 tint: money.rate >= 0 ? Palette.green : Palette.loss,
                 detail: money.isAnnual ? String(localized: "Per year") : String(localized: "So far"), info: .moneyWeighted)
      }
    }
    .padding(.top, 8)
  }

  private func signed(_ value: Double) -> String { (value >= 0 ? "+" : "") + money(value) }

  // MARK: Performance

  // MARK: Allocation

  /// Development only: `-allocation sector` opens on that grouping.
  private static var startAllocation: AllocationMode {
    #if DEBUG
    let arguments = ProcessInfo.processInfo.arguments
    if let index = arguments.firstIndex(of: "-allocation"), arguments.indices.contains(index + 1),
       let mode = AllocationMode.allCases.first(where: { $0.rawValue.lowercased().hasPrefix(arguments[index + 1]) }) {
      return mode
    }
    #endif
    return .holding
  }

  private enum AllocationMode: String, CaseIterable, Identifiable {
    case holding = "Holdings"
    case type = "Asset type"
    case country = "Country"
    case sector = "Sector"
    var id: Self { self }

    var centerCaption: String {
      switch self {
      case .holding: String(localized: "holdings")
      case .type: String(localized: "asset types")
      case .country: String(localized: "countries")
      case .sector: String(localized: "sectors")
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

  /// The eleven standard sectors, with ETFs opened up by what they hold or the index they track.
  private func sectorSlices(_ summary: PortfolioSummary) -> [PortfolioSummary.Slice] {
    var shares: [String: Double] = [:]
    let other = String(localized: "Other")
    for position in summary.positions where position.weight > 0 {
      let symbol = position.holding.symbol
      if position.quote.assetType.uppercased() == "ETF",
         let weights = Sector.weights(ofFund: symbol, name: position.quote.name, holdings: fundHoldings[symbol]) {
        for (sector, weight) in weights { shares[sector.name, default: 0] += position.weight * weight }
      } else {
        shares[Sector.of(symbol)?.name ?? other, default: 0] += position.weight
      }
    }
    return shares.map { PortfolioSummary.Slice(label: $0.key, value: $0.value * summary.totalValue, share: $0.value) }
      // "Other" always last, the rest biggest first.
      .sorted { ($0.label == other ? 0 : $0.value) > ($1.label == other ? 0 : $1.value) }
  }

  private func allocationSection(_ summary: PortfolioSummary) -> some View {
    // Read so the breakdown redraws when stock profiles arrive.
    _ = profilesVersion
    let slices: [PortfolioSummary.Slice] = switch allocation {
    case .holding: summary.allocationByHolding
    case .type: summary.allocationByType
    case .country: countrySlices(summary)
    case .sector: sectorSlices(summary)
    }
    let palette: [Color] = [Palette.buy, Palette.amber, .teal, .indigo, .pink, .orange, .cyan, .purple, .yellow, .gray]
    return VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Allocation") { InfoButton(topic: .allocation) }
      VStack(spacing: 18) {
        // A new grouping starts fresh: no slice carried over from the last one, and a new chart rather than one
        // morphing between different sets of slices (Charts can crash doing that).
        Picker("Group by", selection: Binding(get: { allocation }, set: { mode in
          var instant = Transaction()
          instant.disablesAnimations = true
          withTransaction(instant) {
            allocationAngle = nil
            allocationPick = nil
            allocationHover = nil
            showsAllSlices = false
            allocation = mode
          }
        })) {
          ForEach(AllocationMode.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
        }
        .pickerStyle(.segmented)

        HStack(spacing: 20) {
          let picked = pickedSlice(in: slices)
          Chart(Array(slices.enumerated()), id: \.element.id) { index, slice in
            SectorMark(angle: .value("Value", slice.value), innerRadius: .ratio(0.62), angularInset: 1.5)
              .foregroundStyle(palette[index % palette.count])
              .opacity(picked == nil || picked?.id == slice.id ? 1 : 0.3)
              .cornerRadius(3)
          }
          .id(allocation)
          // Touch and drag around the ring: the middle shows whichever slice is under the finger.
          .chartAngleSelection(value: $allocationAngle)
          .chartBackground { _ in
            VStack(spacing: 0) {
              if let picked {
                Text(picked.share, format: .percent.precision(.fractionLength(picked.share < 0.1 ? 1 : 0)))
                  .font(.title3.bold().monospacedDigit())
                Text(picked.shortLabel ?? picked.label)
                  .font(.caption.weight(.semibold))
                  .foregroundStyle(Palette.secondaryText)
                  .lineLimit(1)
                  .minimumScaleFactor(0.7)
                  .frame(maxWidth: 76)
              } else {
                Text("\(slices.count)")
                  .font(.title2.bold())
                Text(allocation.centerCaption)
                  .font(.caption)
                  .foregroundStyle(Palette.secondaryText)
              }
            }
          }
          .frame(width: 140, height: 140)
          // The picked slice stands out by lifting the ring, a transform rather than new geometry, so it stays smooth
          // under a fast pointer on Mac.
          .scaleEffect(picked == nil ? 1 : 1.03)
          .animation(.smooth(duration: 0.22), value: picked?.id)
          .sensoryFeedback(.selection, trigger: picked?.id)

          VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(slices.prefix(showsAllSlices ? slices.count : 6).enumerated()), id: \.element.id) { index, slice in
              Button {
                withAnimation(.snappy(duration: 0.2)) {
                  allocationAngle = nil
                  allocationPick = allocationPick == slice.id ? nil : slice.id
                }
              } label: {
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
                Text(slice.share, format: .percent.precision(.fractionLength(slice.share < 0.01 ? 1 : 0)))
                  .font(.subheadline.monospacedDigit())
                  .foregroundStyle(.primary)
              }
              .opacity(picked == nil || picked?.id == slice.id ? 1 : 0.45)
              .contentShape(.rect)
              }
              .buttonStyle(.plain)
              .onHover { inside in
                withAnimation(.smooth(duration: 0.22)) {
                  if inside { allocationHover = slice.id } else if allocationHover == slice.id { allocationHover = nil }
                }
              }
            }
          }
        }
        // Every slice, not only the biggest six.
        if slices.count > 6 {
          ShowAllButton(isExpanded: $showsAllSlices)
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

  /// The slice under the finger on the donut, or the one tapped in the list.
  private func pickedSlice(in slices: [PortfolioSummary.Slice]) -> PortfolioSummary.Slice? {
    if let allocationAngle {
      var running = 0.0
      for slice in slices {
        running += slice.value
        if allocationAngle <= running { return slice }
      }
      return slices.last
    }
    return (allocationHover ?? allocationPick).flatMap { id in slices.first { $0.id == id } }
  }

  // MARK: Dividends

  private func dividends(_ summary: PortfolioSummary) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Dividends", subtitle: "Declared dates first, the rest expected from last year") {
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
            DividendFigure(title: "On cost", value: yieldOnCost.formatted(.percent.precision(.fractionLength(2))), info: .yieldOnCost)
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
            // The calendar like a broker's: when to own it by (the ex-date), when it's paid, and whether the company
            // has declared it or it's expected from last year's dates.
            VStack(spacing: 0) {
              ForEach(Array(upcoming.enumerated()), id: \.element.id) { index, payment in
                HStack(spacing: 12) {
                  TickerBadge(symbol: payment.symbol, size: 34)
                  VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                      Text(payment.symbol)
                        .font(.subheadline.weight(.semibold))
                      Text(payment.isDeclared ? "Declared" : "Expected")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(payment.isDeclared ? Palette.green : Palette.secondaryText)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background((payment.isDeclared ? Palette.green : Color.secondary).opacity(0.12), in: .capsule)
                    }
                    Group {
                      if let paid = payment.paymentDate {
                        Text("Ex-date \(payment.date.formatted(.dateTime.day().month(.abbreviated))) · Paid \(paid.formatted(.dateTime.day().month(.abbreviated)))")
                      } else {
                        Text("Ex-date around \(payment.date.formatted(.dateTime.day().month(.abbreviated)))")
                      }
                    }
                    .font(.caption)
                    .foregroundStyle(Palette.secondaryText)
                    .lineLimit(1)
                    .dipwiseScale(0.8)
                  }
                  Spacer(minLength: 8)
                  Text(money(payment.amount))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Palette.green)
                }
                .padding(.vertical, 9)
                .contentShape(.rect)
                .opensStock(payment.symbol)
                .accessibilityElement(children: .combine)
                if index < upcoming.count - 1 { Divider().padding(.leading, 46) }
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
            MiniStat(title: "If the market fell \(crashFall.formatted(percent))", value: risk.crashLoss.map { "−" + ($0 / 0.2 * crashFall).formatted(.currency(code: quotes.baseCurrency).precision(.fractionLength(0))) } ?? "–", color: Palette.loss)
            // The symbol goes in the caption, so the tile's number reads like every other one.
            if let largest = risk.largest {
              MiniStat(title: "Largest: \(largest.symbol)", value: largest.weight.formatted(percent))
            } else {
              MiniStat(title: "Largest position", value: "–")
            }
          }
          // The crash test: how far the market falls is yours to choose, and the tile above follows.
          if risk.crashLoss != nil {
            VStack(alignment: .leading, spacing: 4) {
              Text("Crash test: drag to choose how far the market falls")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Palette.secondaryText)
              Slider(value: $crashFall, in: 0.1...0.5) {
                Text("How far the market falls")
              } minimumValueLabel: {
                Text("10%").font(.caption2.monospacedDigit())
              } maximumValueLabel: {
                Text("50%").font(.caption2.monospacedDigit())
              }
              .tint(Palette.loss)
              .accessibilityValue(crashFall.formatted(percent))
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
          // Swipe to delete, like the watchlist; a long press, or a right-click on a Mac, offers both choices, the way
          // Finder and Mail keep a row's actions. The stock's own page has them too, under Edit Position.
          .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button("Delete", systemImage: "trash", role: .destructive) { delete(position.holding) }
          }
          .contextMenu {
            Button("Remove Position, Keep Watching", systemImage: "binoculars") { clearPosition(position.holding) }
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

  /// Takes the shares and purchases off but keeps the stock and its alerts on the watchlist.
  private func clearPosition(_ holding: Holding) {
    withAnimation(.smooth) {
      holding.shares = 0
      holding.averageCost = 0
      holding.purchasesData = nil
    }
    try? modelContext.save()
    SnapshotPublisher.publish(context: modelContext)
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
  var info: HelpTopic? = nil

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(value)
        .font(.headline.monospacedDigit())
        .lineLimit(1)
        .dipwiseScale(0.5)
      HStack(spacing: 2) {
        Text(title)
          .font(.caption)
          .foregroundStyle(Palette.secondaryText)
        if let info { InfoButton(topic: info, compact: true) }
      }
      .frame(height: 16)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: info == nil ? .combine : .contain)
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

/// The way into Taxes: the tax year and the tax-loss check. A quiet row most of the year, a reminder in November and December.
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
          Text("Taxes")
            .font(.headline)
          Text(count == 0 ? "Your tax year: gains, dividends and allowance" :
               isYearEnd ? "Before the year ends: ^[\(count) position](inflect: true) below what you paid" : "Your tax year, and ^[\(count) position](inflect: true) below what you paid")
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

