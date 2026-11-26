import Charts
import SwiftUI

/// What a locked feature does. Each has a small demo that really responds to touch, on example numbers.
enum LockedFeature: String, Identifiable, CaseIterable {
  case signals, profile, income, compare, dividends, risk, crowd, investors, odds, backtest, exposure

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
                  ("antenna.radiowaves.left.and.right", "Dip Radar", "Stocks in the crowd's buy zone right now.")]
    case .investors: [("trophy.fill", "The top 50", "The flock's best investors over 12 months, anonymous."),
                      ("list.bullet.rectangle.fill", "Their holdings", "What they own and how much."),
                      ("bell.and.waves.left.and.right.fill", "Follow them", "Get a nudge when they buy or sell.")]
    case .odds: [("dice.fill", "30 and 90 days", "The chance each buy and sell zone is reached."),
                 ("hourglass", "Typical wait", "How long reaching it usually takes."),
                 ("chart.line.uptrend.xyaxis", "Likely range", "Where the price could be in a month.")]
    case .backtest: [("arrow.down.to.line", "Your dip size", "5, 10, 15% or any size you choose."),
                     ("clock.arrow.circlepath", "The past year, replayed", "Every time the stock fell that far, the same amount is bought."),
                     ("scalemass.fill", "The verdict", "What every dip buy is worth today, against buying monthly or all at once.")]
    case .exposure: [("square.stack.3d.down.right.fill", "Inside your ETFs", "The companies your ETFs really hold, added to the stocks you own."),
                     ("globe.europe.africa.fill", "Countries", "Where your money is invested, country by country."),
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
          // The feature's own scene opens the sheet, right under the close button: what it does, shown working,
          // with Dippy in it, then the title and one sentence that says it plainly.
          ProFeatureHero(feature: feature)
            .id(feature)
            .transition(.opacity.combined(with: .scale(scale: 0.97)))
          VStack(spacing: 8) {
            Text(feature.title)
              .font(.title.bold())
              .multilineTextAlignment(.center)
            Text(feature.sceneDescription)
              .font(.body)
              .foregroundStyle(.white.opacity(0.8))
              .multilineTextAlignment(.center)
              .fixedSize(horizontal: false, vertical: true)
          }
          VStack(alignment: .leading, spacing: 12) {
            Label {
              Text(feature.hint)
            } icon: {
              Image(systemName: "hand.tap.fill")
                .foregroundStyle(feature.accent)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white.opacity(0.9))
            demo
              .tint(feature.accent)
          }
          .padding(18)
          .frame(maxWidth: .infinity, alignment: .leading)
          .background(.white.opacity(0.08), in: .rect(cornerRadius: 24, style: .continuous))
          .id("demo-\(feature.rawValue)")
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
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .close) { dismiss() }
        }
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
                .foregroundStyle(other.accent)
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
      .frame(height: 120)
      .accessibilityLabel("A year of example prices with a dot at every dip bought")
      bigNumber(dipReturn.map { $0.formatted(signed) } ?? "–")
        .animation(.snappy, value: buys)
      Slider(value: $dip, in: 0.03...0.25, step: 0.01) { Text("Dip size") }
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
      Slider(value: $monthly, in: 100...3000, step: 100) { Text("Monthly investment") }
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
                Capsule().fill(Palette.buy.opacity(0.45)).frame(width: geometry.size.width * row.funds * 8)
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
