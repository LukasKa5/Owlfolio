import Charts
import SwiftUI

/// What a locked feature does. Each has a small demo that really responds to touch, on example numbers.
enum LockedFeature: String, Identifiable, CaseIterable {
  case signals, profile, income, compare, dividends, risk, crowd, investors, odds, backtest, exposure
  case alerts, headsUp, scanner, live, realtime

  var id: Self { self }

  var title: LocalizedStringKey {
    switch self {
    case .signals: "Know what's happening right now"
    case .profile: "See how you really invest"
    case .income: "See when your income goal arrives"
    case .compare: "Are you beating the market?"
    case .dividends: "See every dividend coming"
    case .risk: "Know what a crash would cost you"
    case .crowd: "See where the crowd is buying"
    case .investors: "See what top investors hold"
    case .odds: "See your odds before you wait"
    case .backtest: "See what buying every dip earned"
    case .exposure: "See what you really own"
    case .alerts: "Watch every stock you care about"
    case .headsUp: "Hear it's coming before it's here"
    case .scanner: "See every dip, not just the top"
    case .live: "See the flock move as it happens"
    case .realtime: "Prices the second they change"
    }
  }

  var shortTitle: LocalizedStringKey {
    switch self {
    case .signals: "Live signals"
    case .profile: "Your Profile"
    case .income: "Income planner"
    case .compare: "You vs the market"
    case .dividends: "Dividend calendar"
    case .risk: "Crash test"
    case .crowd: "Crowd report"
    case .investors: "Top investors"
    case .odds: "Your odds"
    case .backtest: "Every dip, replayed"
    case .exposure: "What you really own"
    case .alerts: "Unlimited alerts"
    case .headsUp: "Heads-up alerts"
    case .scanner: "Full Dip Scanner"
    case .live: "Live flock feed"
    case .realtime: "Real-time prices"
    }
  }

  var symbol: String {
    switch self {
    case .signals: "dot.radiowaves.left.and.right"
    case .profile: "person.text.rectangle.fill"
    case .income: "leaf.circle.fill"
    case .compare: "flag.checkered"
    case .dividends: "calendar"
    case .risk: "shield.lefthalf.filled"
    case .crowd: "person.3.fill"
    case .investors: "trophy.fill"
    case .odds: "dice.fill"
    case .backtest: "arrow.down.to.line"
    case .exposure: "square.stack.3d.down.right.fill"
    case .alerts: "bell.badge.fill"
    case .headsUp: "bell.and.waves.left.and.right.fill"
    case .scanner: "magnifyingglass"
    case .live: "dot.radiowaves.left.and.right"
    case .realtime: "bolt.fill"
    }
  }





  var benefits: [(symbol: String, title: LocalizedStringKey, detail: LocalizedStringKey)] {
    switch self {
    case .signals: [("bolt.fill", "Live signals", "RSI, MACD, trend crosses and volume spikes on your stocks."),
                    ("text.bubble.fill", "In plain words", "What each signal means, without the jargon."),
                    ("bell.badge.fill", "As alerts", "Turn any signal into an alert with one tap.")]
    case .profile: [("person.text.rectangle.fill", "Investor DNA", "Patience, diversification and discipline, scored."),
                    ("eye.fill", "Blind spots", "The risks Dippy spots in your portfolio today."),
                    ("person.3.fill", "You vs the flock", "How your results compare, anonymously.")]
    case .income: [("leaf.fill", "Your goal", "Pick the monthly income you want from dividends."),
                   ("calendar.badge.clock", "The year you get there", "Based on your yield and how much you add."),
                   ("slider.horizontal.3", "Play with it", "Change what you invest and watch the date move.")]
    case .compare: [("flag.checkered", "Any benchmark", "S&P 500, Nasdaq, a world ETF, or any stock."),
                    ("chart.xyaxis.line", "Side by side", "Both lines on one chart, over any period."),
                    ("trophy.fill", "The verdict", "Ahead or behind, in points you can feel.")]
    case .dividends: [("calendar", "Calendar", "Every payment you can expect, month by month."),
                      ("banknote.fill", "Amounts", "What arrives, worked out from your shares."),
                      ("bell.fill", "Reminders", "Know before a dividend's cut-off date.")]
    case .risk: [("shield.lefthalf.filled", "Crash test", "What a 10–50% fall would cost you, in money."),
                 ("waveform.path.ecg", "How you move", "Volatility, worst day and how you move with the market."),
                 ("chart.pie.fill", "Concentration", "Where one position carries too much.")]
    case .crowd: [("person.3.fill", "Crowd zones", "Where the flock plans to buy and sell any stock."),
                  ("checkmark.seal.fill", "Did it work?", "How buying the dip worked out for the flock."),
                  ("antenna.radiowaves.left.and.right", "Crowd Picks", "Stocks in the crowd's buy zone right now.")]
    case .investors: [("trophy.fill", "The top 50", "The flock's best investors over 12 months, anonymous."),
                      ("list.bullet.rectangle.fill", "Their holdings", "What they own and how much."),
                      ("bell.and.waves.left.and.right.fill", "Follow them", "Get a nudge when they buy or sell.")]
    case .odds: [("dice.fill", "30 and 90 days", "The chance each buy and sell zone is reached."),
                 ("hourglass", "Typical wait", "How long reaching it usually takes."),
                 ("chart.line.uptrend.xyaxis", "Likely range", "Where the price could be in a month.")]
    case .backtest: [("arrow.down.to.line", "Your dip size", "Any size you choose, from a 2% wobble to a 40% crash."),
                     ("clock.arrow.circlepath", "The past year, replayed", "Every time the stock fell that far, the same amount is bought."),
                     ("scalemass.fill", "The verdict", "What every dip buy is worth today, against buying monthly or all at once.")]
    case .alerts: [("infinity", "No limit", "Buy zones, sell zones and smart alerts on every stock you watch."),
                   ("bell.badge.fill", "Even when closed", "Dippy checks around the clock and taps you the moment one fires."),
                   ("repeat", "Again and again", "An alert can come back every time the price returns.")]
    case .headsUp: [("bell.and.waves.left.and.right.fill", "A nudge first", "A heads-up when a stock gets close to your zone, before it arrives."),
                    ("slider.horizontal.3", "You choose how close", "From 2% to 10% away, per alert or for all of them."),
                    ("clock.fill", "Time to get ready", "Check your cash and your plan before the moment comes.")]
    case .scanner: [("list.number", "Every dip", "The whole list, not just the top three."),
                    ("line.3.horizontal.decrease", "Three ways to look", "Furthest from the high, near the 52-week low, or oversold."),
                    ("plus.circle.fill", "One tap to watch", "Open any dip and add it to your watchlist.")]
    case .live: [("dot.radiowaves.left.and.right", "As it happens", "Every buy, sell and new alert in the flock, live and anonymous."),
                 ("person.3.fill", "Who's moving", "See when many investors act on the same stock."),
                 ("bell.fill", "Never miss a rush", "Spot a stock the crowd is piling into while it's happening.")]
    case .realtime: [("bolt.fill", "No delay", "Prices the moment they change, instead of 15 minutes late."),
                     ("bell.badge.fill", "Faster alerts", "Your zones checked against the live price."),
                     ("chart.xyaxis.line", "Live charts", "Today's line moves as the market does.")]
    case .exposure: [("square.stack.3d.down.right.fill", "Inside your ETFs", "The companies your ETFs really hold, added to the stocks you own."),
                     ("circle.lefthalf.filled", "Yours or through funds", "How much of each company you hold yourself and how much comes through your ETFs."),
                     ("exclamationmark.triangle.fill", "Hidden overlap", "When one company is a big part of your money through several funds.")]
    }
  }

  var hint: LocalizedStringKey {
    switch self {
    case .signals: "Tap a signal to see what it means."
    case .profile: "Tap a trait to see what it says about you."
    case .income: "Drag to change how much you invest."
    case .compare: "Pick what to compare with."
    case .dividends: "Tap a month."
    case .risk: "Drag to choose how far the market falls."
    case .crowd: "Tap a stock."
    case .investors: "Tap an investor."
    case .odds: "Drag to move your buy price."
    case .backtest: "Drag to change how big a dip has to be."
    case .exposure: "Tap a company to see where it comes from."
    case .alerts: "Tap a stock to let Dippy watch it."
    case .headsUp: "Drag to choose how close is close."
    case .scanner: "Pick how to look for dips."
    case .live: "Watch the feed come in."
    case .realtime: "Switch between delayed and live."
    }
  }
}

/// Behind every locked feature: try it on example numbers, then decide.
struct ProFeatureTour: View {
  @State private var feature: LockedFeature
  @Environment(\.dismiss) private var dismiss
  @Environment(SubscriptionManager.self) private var subscription
  @State private var showsPaywall = false
  @State private var phase = 0
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  init(feature: LockedFeature) {
    _feature = State(initialValue: feature)
  }

  var body: some View {
    NavigationStack {
      Group {
      ScrollView {
        VStack(spacing: 20) {
          // Dippy and the title start right under the close button: the Pro badge sits in the bar beside it, so the
          // sheet opens on the feature, not on empty space.
          VStack(spacing: 8) {
            LivelyOwl(mood: .calm)
              .frame(width: 52, height: 60)
              .accessibilityHidden(true)
            Text(feature.title)
              .font(.title.bold())
              .multilineTextAlignment(.center)
          }
          Text(feature.hint)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white.opacity(0.85))
            .multilineTextAlignment(.center)
            .padding(.top, 6)
          demo
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.08), in: .rect(cornerRadius: 24, style: .continuous))
          .id(feature)
          Label("Example numbers. Pro uses yours.", systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(.white.opacity(0.8))
          VStack(alignment: .leading, spacing: 12) {
            Text("How it works").font(.title3.bold())
            StoryTimeline(steps: feature.benefits.map { StoryStep(symbol: $0.symbol, title: $0.title, detail: $0.detail) },
                          phase: phase)
          }
          .task(id: feature) {
            await StoryTimeline.play(steps: feature.benefits.count, hold: .seconds(2.8), rest: .seconds(3), reduceMotion: reduceMotion) { step in
              phase = step
            }
          }
          moreInPro
        }
        .padding(.horizontal, 24)
        #if os(macOS)
        // A Mac sheet's bar is part of its window, so Dippy gets a little air under it.
        .padding(.top, 18)
        #endif
        .padding(.bottom, 24)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        .dipwiseNoSideScroll()
      }
      // The offer in one place, always at the bottom, one tap away and never covering the demo.
      .safeAreaInset(edge: .bottom, spacing: 0) {
        TrialButton { showsPaywall = true }
            .frame(maxWidth: 516)
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity)
            .background(Brand.nightMiddle.ignoresSafeArea(edges: .bottom))
      }
      .foregroundStyle(.white)
      .background(Brand.nightMiddle.ignoresSafeArea())
      .dipwiseSheetClose { dismiss() }
      .toolbar {
        ToolbarItem(placement: .principal) {
          ProBadge()
        }
        .sharedBackgroundVisibility(.hidden)
      }
      #if os(iOS)
      .navigationBarTitleDisplayMode(.inline)
      #endif
      }
      .dipwiseSheetBars()
    }
    .dipwiseNavySheet()
    .dipwiseMacSheet(width: 600, height: 720)
    .environment(\.colorScheme, .dark)
    .dipwiseSheet(isPresented: $showsPaywall, onDismiss: {
      if subscription.isPro { dismiss() }
    }) { PaywallView() }
  }

  /// Every other demo, one tap away.
  private var moreInPro: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("More in Pro").font(.headline)
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
        ForEach(LockedFeature.allCases.filter { $0 != feature }) { other in
          Button {
            withAnimation(.smooth) { feature = other }
          } label: {
            HStack(spacing: 10) {
              Image(systemName: other.symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.buy)
                .frame(width: 22)
              Text(other.shortTitle)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
              Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .background(.white.opacity(0.07), in: .rect(cornerRadius: 16, style: .continuous))
            .contentShape(.rect)
          }
          .buttonStyle(.plain)
          .accessibilityHint("Shows how it works")
        }
      }
    }
  }

  @ViewBuilder
  private var demo: some View {
    switch feature {
    case .signals: SignalsDemo()
    case .profile: ProfileDemo()
    case .income: IncomeDemo()
    case .compare: CompareDemo()
    case .dividends: DividendsDemo()
    case .risk: RiskDemo()
    case .crowd: CrowdDemo()
    case .investors: InvestorsDemo()
    case .odds: OddsDemo()
    case .backtest: BacktestDemo()
    case .exposure: ExposureDemo()
    case .alerts: AlertsDemo()
    case .headsUp: HeadsUpDemo()
    case .scanner: ScannerDemo()
    case .live: LiveDemo()
    case .realtime: RealtimeDemo()
    }
  }
}

// MARK: - Demos

private func bigNumber(_ text: String, color: Color = Palette.buy) -> some View {
  Text(text)
    .font(.system(size: 54, weight: .bold, design: .rounded).monospacedDigit())
    .foregroundStyle(color)
    .contentTransition(.numericText())
    .lineLimit(1)
    .dipwiseScale(0.5)
}

private struct DemoChoice: View {
  var title: LocalizedStringKey
  var isOn: Bool
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      Text(title)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(isOn ? Palette.onTint : .white)
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(isOn ? AnyShapeStyle(Palette.buy) : AnyShapeStyle(.white.opacity(0.1)), in: .capsule)
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isOn ? .isSelected : [])
    .sensoryFeedback(.selection, trigger: isOn)
  }
}

private struct RiskDemo: View {
  @State private var drop = 20.0
  private let portfolio = 50_000.0, beta = 1.3

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("If the market fell \(Int(drop))%, this portfolio would likely lose")
        .font(.headline)
      bigNumber((portfolio * beta * drop / 100).formatted(.currency(code: "USD").precision(.fractionLength(0))), color: Palette.loss)
        .animation(.snappy, value: drop)
      Slider(value: $drop, in: 5...50) { Text("Market fall") }
        .tint(Palette.buy)
      Text("This $50,000 example moves about 1.3× as much as the S&P 500.")
        .font(.footnote)
        .foregroundStyle(.white.opacity(0.8))
    }
  }
}

private struct BacktestDemo: View {
  @State private var dip = 0.10
  /// A year of example closes: a climb with a few real pullbacks along the way.
  private static let closes: [Double] = (0..<252).map { day in
    let d = Double(day)
    return 100 + d * 0.12 + 7 * sin(d / 13) + 4 * sin(d / 4.3) - 9 * exp(-pow((d - 150) / 14, 2))
  }

  private var buys: [Int] {
    var high = Self.closes[0], result: [Int] = []
    for (index, close) in Self.closes.enumerated().dropLast() {
      high = max(high, close)
      if close <= high * (1 - dip) { result.append(index); high = close }
    }
    return result
  }

  private var dipReturn: Double? {
    guard !buys.isEmpty, let today = Self.closes.last else { return nil }
    let shares = buys.map { 1 / Self.closes[$0] }.reduce(0, +)
    return shares * today / Double(buys.count) - 1
  }

  var body: some View {
    let signed = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(1)).sign(strategy: .always())
    VStack(alignment: .leading, spacing: 12) {
      Text(buys.isEmpty ? "No \(dip.formatted(.percent.precision(.fractionLength(0)))) dip this year: nothing to buy."
                        : "Buying every \(dip.formatted(.percent.precision(.fractionLength(0)))) dip: \(buys.count) buys")
        .font(.headline)
        .contentTransition(.numericText())
      Chart {
        ForEach(Array(Self.closes.enumerated()), id: \.offset) { index, close in
          LineMark(x: .value("Day", index), y: .value("Price", close))
            .foregroundStyle(.white.opacity(0.75))
        }
        ForEach(buys, id: \.self) { index in
          PointMark(x: .value("Day", index), y: .value("Price", Self.closes[index]))
            .foregroundStyle(Palette.buy)
            .symbolSize(60)
        }
      }
      .chartXAxis(.hidden)
      .chartYAxis(.hidden)
      .chartYScale(domain: (Self.closes.min() ?? 0) - 4...(Self.closes.max() ?? 1) + 4)
      .frame(height: 120)
      .accessibilityLabel("A year of example prices with a dot at every dip bought")
      bigNumber(dipReturn.map { $0.formatted(signed) } ?? "–")
        .animation(.snappy, value: buys)
      Slider(value: Binding { dip } set: { dip = ($0 * 100).rounded() / 100 }, in: 0.03...0.25) { Text("Dip size") }
        .tint(Palette.buy)
      Text("Against +14.0% buying the same amount every month.")
        .font(.footnote)
        .foregroundStyle(.white.opacity(0.8))
    }
  }
}

private struct OddsDemo: View {
  @State private var fall = 8.0

  private var odds: Double {
    // Reaching a level within 30 days, for a stock with typical volatility.
    let sigma = 0.11, z = fall / 100 / sigma
    return min(0.99, 2 * (1 - 0.5 * (1 + erf(z / 2.0.squareRoot()))))
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Odds of NVDA falling \(Int(fall))% within 30 days")
        .font(.headline)
      HStack(spacing: 16) {
        ZStack {
          Circle().stroke(.white.opacity(0.12), lineWidth: 12)
          Circle()
            .trim(from: 0, to: odds)
            .stroke(Palette.buy, style: StrokeStyle(lineWidth: 12, lineCap: .round))
            .rotationEffect(.degrees(-90))
          Text(odds, format: .percent.precision(.fractionLength(0)))
            .font(.title.bold().monospacedDigit())
            .contentTransition(.numericText())
        }
        .frame(width: 118, height: 118)
        .animation(.snappy, value: odds)
        Text("Out of 100 likely paths, about \(Int((odds * 100).rounded())) reach this price.")
          .font(.subheadline)
          .fixedSize(horizontal: false, vertical: true)
      }
      Slider(value: $fall, in: 2...30) { Text("Buy price") }
        .tint(Palette.buy)
    }
  }
}

private struct IncomeDemo: View {
  @State private var monthly = 500.0
  private let goal = 1_000.0

  private var years: Double {
    // Dividends at 3.5% with 7% total growth a year, until they pay the goal each month.
    let needed = goal * 12 / 0.035, rate = 0.07 / 12
    let months = log(needed * rate / monthly + 1) / log(1 + rate)
    return months / 12
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Investing \(Int(monthly).formatted(.currency(code: "USD").precision(.fractionLength(0)))) a month, you reach $1,000 a month in dividends in")
        .font(.headline)
      bigNumber(String(localized: "\(Int(years.rounded())) years"))
        .animation(.snappy, value: years)
      Slider(value: Binding { monthly } set: { monthly = ($0 / 100).rounded() * 100 }, in: 100...3000) { Text("Monthly investment") }
        .tint(Palette.buy)
    }
  }
}

private struct CompareDemo: View {
  private enum Benchmark: String, CaseIterable, Identifiable {
    case sp = "S&P 500", nasdaq = "Nasdaq", world = "World ETF"
    var id: Self { self }
    var growth: Double {
      switch self {
      case .sp: 0.14
      case .nasdaq: 0.24
      case .world: 0.1
      }
    }
  }

  @State private var benchmark = Benchmark.sp
  private let mine = 0.18

  private func series(_ total: Double, seed: Double) -> [Double] {
    (0...24).map { total * Double($0) / 24 + 0.012 * sin(Double($0) * seed) }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 8) {
        ForEach(Benchmark.allCases) { option in
          DemoChoice(title: LocalizedStringKey(option.rawValue), isOn: benchmark == option) {
            withAnimation(.smooth) { benchmark = option }
          }
        }
      }
      Chart {
        ForEach(Array(series(mine, seed: 0.9).enumerated()), id: \.offset) { index, value in
          LineMark(x: .value("Week", index), y: .value("Return", value), series: .value("Line", "You"))
            .foregroundStyle(Palette.buy)
        }
        ForEach(Array(series(benchmark.growth, seed: 0.6).enumerated()), id: \.offset) { index, value in
          LineMark(x: .value("Week", index), y: .value("Return", value), series: .value("Line", "Market"))
            .foregroundStyle(.white.opacity(0.8))
        }
      }
      .chartXAxis(.hidden)
      .chartYAxis(.hidden)
      .frame(height: 130)
      .accessibilityLabel("Your portfolio compared with \(benchmark.rawValue)")
      Text(mine >= benchmark.growth ? "This portfolio is \(Int((mine - benchmark.growth) * 100)) points ahead of \(benchmark.rawValue)."
                                    : "This portfolio is \(Int((benchmark.growth - mine) * 100)) points behind \(benchmark.rawValue).")
        .font(.headline)
    }
  }
}

private struct DividendsDemo: View {
  private static let months = Calendar.current.shortMonthSymbols
  private let amounts = [42.0, 18, 96, 44, 21, 104, 46, 19, 112, 48, 22, 121]
  @State private var selected = 2

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("\(Self.months[selected]): \(amounts[selected].formatted(.currency(code: "USD").precision(.fractionLength(0)))) coming")
        .font(.headline)
        .contentTransition(.numericText())
      HStack(alignment: .bottom, spacing: 5) {
        ForEach(amounts.indices, id: \.self) { index in
          Button {
            withAnimation(.snappy) { selected = index }
          } label: {
            RoundedRectangle(cornerRadius: 5)
              .fill(selected == index ? Palette.buy : .white.opacity(0.22))
              .frame(height: 18 + amounts[index])
              .frame(maxWidth: .infinity, minHeight: 44, alignment: .bottom)
              .contentShape(.rect)
          }
          .buttonStyle(.plain)
          .accessibilityLabel("\(Self.months[index]), \(amounts[index].formatted(.currency(code: "USD").precision(.fractionLength(0))))")
        }
      }
      .frame(height: 140, alignment: .bottom)
      .sensoryFeedback(.selection, trigger: selected)
    }
  }
}

private struct ProfileDemo: View {
  private let traits: [(LocalizedStringKey, Double, LocalizedStringKey)] = [
    ("Patience", 0.72, "You wait for your price more often than most investors."),
    ("Diversification", 0.38, "Your top stock decides most of your result."),
    ("Discipline", 0.61, "You follow your own plan about 6 times out of 10."),
  ]
  @State private var selected = 1

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      ForEach(traits.indices, id: \.self) { index in
        Button {
          withAnimation(.snappy) { selected = index }
        } label: {
          VStack(alignment: .leading, spacing: 6) {
            Text(traits[index].0)
              .font(.subheadline.weight(.semibold))
            GeometryReader { geometry in
              Capsule().fill(.white.opacity(0.12))
                .overlay(alignment: .leading) {
                  Capsule().fill(selected == index ? Palette.buy : .white.opacity(0.82))
                    .frame(width: geometry.size.width * traits[index].1)
                }
            }
            .frame(height: 10)
          }
          .frame(minHeight: 44)
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
      }
      Text(traits[selected].2)
        .font(.headline)
        .fixedSize(horizontal: false, vertical: true)
    }
  }
}

private struct SignalsDemo: View {
  private let signals: [(LocalizedStringKey, LocalizedStringKey)] = [
    ("Oversold", "NVDA has fallen quickly. RSI is under 30, where dip buyers often start looking."),
    ("Golden cross", "AAPL's 50-day average just rose above its 200-day, which many read as a new uptrend."),
    ("Volume spike", "TSLA traded three times its usual volume today. Something is going on."),
  ]
  @State private var selected = 0

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      ViewThatFits {
        HStack(spacing: 8) { choices }
        VStack(alignment: .leading, spacing: 8) { choices }
      }
      Text(signals[selected].1)
        .font(.headline)
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  private var choices: some View {
    ForEach(signals.indices, id: \.self) { index in
      DemoChoice(title: signals[index].0, isOn: selected == index) {
        withAnimation(.snappy) { selected = index }
      }
    }
  }
}

private struct CrowdDemo: View {
  private let stocks: [(String, String, Double)] = [("NVDA", "$195–$205", 0.74), ("AAPL", "$300–$320", 0.63), ("TSLA", "$310–$340", 0.41)]
  @State private var selected = 0

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 8) {
        ForEach(stocks.indices, id: \.self) { index in
          DemoChoice(title: LocalizedStringKey(stocks[index].0), isOn: selected == index) {
            withAnimation(.snappy) { selected = index }
          }
        }
      }
      bigNumber(stocks[selected].2.formatted(.percent.precision(.fractionLength(0))))
      Text("of the flock is waiting to buy \(stocks[selected].0), most of them at \(stocks[selected].1).")
        .font(.headline)
        .fixedSize(horizontal: false, vertical: true)
    }
  }
}

private struct InvestorsDemo: View {
  private let investors: [(String, String, String)] = [("Owl 1312", "+46%", "NVDA, META, AMD"), ("Owl 3254", "+44%", "AMZN, GOOGL, MSFT"), ("Owl 0871", "+39%", "VOO, ASML, O")]
  @State private var selected = 0

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      ViewThatFits {
        HStack(spacing: 8) { choices }
        VStack(alignment: .leading, spacing: 8) { choices }
      }
      bigNumber(investors[selected].1)
      Text("over 12 months. Largest holdings: \(investors[selected].2).")
        .font(.headline)
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  private var choices: some View {
    ForEach(investors.indices, id: \.self) { index in
      DemoChoice(title: LocalizedStringKey(investors[index].0), isOn: selected == index) {
        withAnimation(.snappy) { selected = index }
      }
    }
  }
}

private struct ExposureDemo: View {
  private let rows: [(name: String, direct: Double, funds: Double)] = [("Apple", 0.04, 0.052), ("NVIDIA", 0.03, 0.05), ("Microsoft", 0, 0.047), ("Amazon", 0.02, 0.026)]
  @State private var selected = 0

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
        Button { withAnimation(.snappy) { selected = index } } label: {
          VStack(alignment: .leading, spacing: 4) {
            HStack {
              Text(row.name).font(.subheadline.weight(.semibold))
              Spacer()
              Text((row.direct + row.funds).formatted(.percent.precision(.fractionLength(1)))).font(.subheadline.weight(.bold).monospacedDigit())
            }
            GeometryReader { geometry in
              HStack(spacing: 2) {
                Capsule().fill(Palette.buy).frame(width: geometry.size.width * row.direct * 8)
                Capsule().fill(Palette.throughFunds).frame(width: geometry.size.width * row.funds * 8)
              }
            }
            .frame(height: 8)
            if selected == index {
              Text("\(row.direct.formatted(.percent.precision(.fractionLength(1)))) directly, \(row.funds.formatted(.percent.precision(.fractionLength(1)))) through your ETFs")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.75))
            }
          }
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
      }
    }
  }
}


// MARK: - Demos for the alerts, the scanner, the live feed and real-time prices

private struct AlertsDemo: View {
  /// Each stock carries a buy and a sell zone, two alerts, the way most people set them up: five stocks fill the free
  /// plan's ten, and the sixth needs Pro. The same limit the app really has.
  @State private var watched: Set<String> = ["NVDA", "AAPL", "AMZN", "META"]
  private let stocks = [("NVDA", "Buy at $206 · Sell at $260"), ("AAPL", "Buy at $306 · Sell at $360"),
                        ("AMZN", "Buy at $236 · Sell at $290"), ("META", "Buy at $700 · Sell at $810"),
                        ("MSFT", "Buy at $480 · Sell at $560"), ("TSLA", "Buy at $380 · Sell at $520")]
  private let limit = FreeTier.maxActiveAlerts
  private var used: Int { watched.count * 2 }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      VStack(alignment: .leading, spacing: 6) {
        HStack(alignment: .firstTextBaseline) {
          Text(used > limit ? "\(used) alerts" : "\(used) of \(limit) free alerts")
            .font(.headline)
            .contentTransition(.numericText())
          Spacer()
          if used > limit {
            Label("Pro", systemImage: "infinity")
              .font(.subheadline.weight(.bold))
              .foregroundStyle(Palette.buy)
              .transition(.scale.combined(with: .opacity))
          }
        }
        // The free plan's ten as a bar that fills up; past it, the bar turns green: no limit with Pro.
        ProgressView(value: Double(min(used, limit)), total: Double(limit))
          .tint(used > limit ? Palette.buy : used == limit ? Palette.amber : .white)
        Text(used > limit ? "No limit with Pro. Watch every stock you care about." :
             used == limit ? "That's the free plan full. Tap another stock to see Pro." : "Tap a stock to add its buy and sell alerts.")
          .font(.caption)
          .foregroundStyle(.white.opacity(0.8))
          .contentTransition(.opacity)
      }
      ForEach(stocks, id: \.0) { symbol, plan in
        let on = watched.contains(symbol)
        Button {
          withAnimation(.snappy) { if on { watched.remove(symbol) } else { watched.insert(symbol) } }
        } label: {
          HStack(spacing: 12) {
            TickerBadge(symbol: symbol, size: 32)
            VStack(alignment: .leading, spacing: 0) {
              Text(symbol).font(.subheadline.weight(.semibold))
              Text(plan).font(.caption).foregroundStyle(.white.opacity(0.75))
            }
            Spacer()
            Image(systemName: on ? "bell.fill" : "bell")
              .foregroundStyle(on ? Palette.buy : .white.opacity(0.5))
              .contentTransition(.symbolEffect(.replace))
          }
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityValue(on ? "Watching" : "Off")
      }
    }
  }
}

private struct HeadsUpDemo: View {
  @State private var distance = 0.06
  @State private var threshold = 0.05

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("NVDA is \(distance.formatted(.percent.precision(.fractionLength(1)))) from your buy zone")
        .font(.headline)
        .contentTransition(.numericText())
      if distance <= threshold {
        HStack(spacing: 10) {
          Image(systemName: "bell.and.waves.left.and.right.fill").foregroundStyle(Palette.amber)
          VStack(alignment: .leading, spacing: 1) {
            Text("NVDA is close to your buy zone").font(.subheadline.weight(.semibold))
            Text("Just \(distance.formatted(.percent.precision(.fractionLength(1)))) to go. Get ready.").font(.caption).foregroundStyle(.white.opacity(0.8))
          }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.1), in: .rect(cornerRadius: 16, style: .continuous))
        .transition(.move(edge: .top).combined(with: .opacity))
      }
      Slider(value: $distance.animation(.snappy), in: 0.01...0.15) { Text("Distance to the zone") }
      Text("A heads-up comes at \(threshold.formatted(.percent.precision(.fractionLength(0)))) away.")
        .font(.caption)
        .foregroundStyle(.white.opacity(0.75))
    }
  }
}

private struct ScannerDemo: View {
  @State private var mode = 0
  private let lists: [[(String, String)]] = [
    [("RHM.DE", "−50.3%"), ("NKE", "−47.9%"), ("ORCL", "−42.3%"), ("VOW3.DE", "−36.6%"), ("IFX.DE", "−36.4%")],
    [("PFE", "+2.1%"), ("NKE", "+3.4%"), ("INTC", "+4.0%"), ("BA", "+4.6%"), ("DIS", "+4.9%")],
    [("UNH", "RSI 24"), ("ADBE", "RSI 27"), ("NKE", "RSI 28"), ("PEP", "RSI 29"), ("ORCL", "RSI 29")],
  ]

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Picker("Look for", selection: $mode.animation(.snappy)) {
        Text("From High").tag(0)
        Text("Near Low").tag(1)
        Text("Oversold").tag(2)
      }
      .pickerStyle(.segmented)
      ForEach(Array(lists[mode].enumerated()), id: \.element.0) { index, item in
        HStack(spacing: 12) {
          Text("\(index + 1)").font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(.white.opacity(0.6)).frame(width: 20)
          TickerBadge(symbol: item.0, size: 30)
          Text(item.0).font(.subheadline.weight(.semibold))
          Spacer()
          Text(item.1).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(mode == 2 ? Palette.amber : (mode == 1 ? Palette.buy : Palette.sell))
        }
        .transition(.opacity)
      }
    }
  }
}

private struct LiveDemo: View {
  @State private var shown = 2
  private let events = [("NVDA", "An investor set a buy zone", "bell.fill"), ("PLTR", "3 investors bought", "cart.fill"),
                        ("AAPL", "An investor took profit", "arrow.up.right"), ("AMD", "12 new alerts this hour", "flame.fill"),
                        ("ASML", "An investor bought the dip", "arrow.down.right")]

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      ForEach(events.prefix(shown), id: \.0) { symbol, text, icon in
        HStack(spacing: 12) {
          TickerBadge(symbol: symbol, size: 30)
          VStack(alignment: .leading, spacing: 0) {
            Text(symbol).font(.subheadline.weight(.semibold))
            Text(text).font(.caption).foregroundStyle(.white.opacity(0.8))
          }
          Spacer()
          Image(systemName: icon).foregroundStyle(Palette.buy)
        }
        .transition(.move(edge: .top).combined(with: .opacity))
      }
    }
    .task {
      while shown < events.count && !Task.isCancelled {
        try? await Task.sleep(for: .seconds(1.4))
        withAnimation(.snappy) { shown += 1 }
      }
    }
  }
}

private struct RealtimeDemo: View {
  @State private var live = true
  @State private var tick = 0

  private var price: Double { 228.52 + (live ? sin(Double(tick) / 2) * 0.9 : 0) }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Picker("Prices", selection: $live.animation(.snappy)) {
        Text("Delayed").tag(false)
        Text("Live").tag(true)
      }
      .pickerStyle(.segmented)
      HStack(alignment: .firstTextBaseline) {
        Text("NVDA").font(.headline)
        Spacer()
        Text(price, format: .currency(code: "USD"))
          .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
          .contentTransition(.numericText(value: price))
      }
      Label(live ? "Live, right now" : "From 15 minutes ago", systemImage: live ? "bolt.fill" : "clock")
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(live ? Palette.buy : .white.opacity(0.7))
    }
    .task {
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(1))
        withAnimation(.snappy) { tick += 1 }
      }
    }
  }
}
