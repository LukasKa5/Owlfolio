import Charts
import SwiftUI

/// What a locked feature does. Each has a small demo that really responds to touch, on example numbers.
enum LockedFeature: String, Identifiable {
  case signals, profile, income, compare, dividends, risk, crowd, investors, odds, earnings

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
    case .earnings: "Know what earnings mean for your plan"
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
    case .earnings: "Drag to see how far a report could reach."
    }
  }
}

/// Behind every locked feature: try it on example numbers, then decide.
struct ProFeatureTour: View {
  var feature: LockedFeature
  @Environment(\.dismiss) private var dismiss
  @Environment(SubscriptionManager.self) private var subscription
  @State private var showsPaywall = false

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 20) {
          VStack(spacing: 8) {
            ProBadge()
            Text(feature.title)
              .font(.title.bold())
              .multilineTextAlignment(.center)
            Text(feature.hint)
              .font(.body)
              .foregroundStyle(.white.opacity(0.8))
              .multilineTextAlignment(.center)
          }
          .padding(.top, 8)
          demo
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.08), in: .rect(cornerRadius: 24, style: .continuous))
          Label("Example numbers. Pro uses yours.", systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(.white.opacity(0.8))
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 16)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        Button {
          showsPaywall = true
        } label: {
          Text("Unlock with Pro")
            .font(.headline)
            .foregroundStyle(Palette.onTint)
            .frame(maxWidth: 516, minHeight: 54)
            .background(Palette.buy, in: .capsule)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 22)
        .padding(.vertical, 10)
      }
      .foregroundStyle(.white)
      .background(Brand.nightMiddle.ignoresSafeArea())
      #if os(iOS)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Close", systemImage: "xmark") { dismiss() }
        }
      }
      #endif
    }
    .dipwiseMacClose { dismiss() }
    .dipwiseMacSheet(width: 600, height: 720)
    .environment(\.colorScheme, .dark)
    .dipwiseSheet(isPresented: $showsPaywall, onDismiss: {
      if subscription.isPro { dismiss() }
    }) { PaywallView() }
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
    case .earnings: EarningsDemo()
    }
  }
}

// MARK: - Demos

private struct EarningsDemo: View {
  /// Reactions to the last eight reports.
  private let moves = [-9.1, 6.2, -4.3, 11.5, -7.8, 3.1, -12.4, 5.6]
  @State private var away = 6.0

  private var hits: Int { moves.filter { $0 <= -away }.count }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Your buy zone is \(Int(away))% below today's price. Past reports that fell this far:")
        .font(.headline)
      bigNumber(String(localized: "\(hits) of \(moves.count)"))
        .animation(.snappy, value: hits)
      HStack(alignment: .center, spacing: 6) {
        ForEach(moves.indices, id: \.self) { index in
          RoundedRectangle(cornerRadius: 4)
            .fill(moves[index] <= -away ? Palette.buy : .white.opacity(0.2))
            .frame(height: 12 + abs(moves[index]) * 5)
            .frame(maxWidth: .infinity)
        }
      }
      .frame(height: 76)
      .accessibilityHidden(true)
      Slider(value: $away, in: 2...14) { Text("Distance to your zone") }
        .tint(Palette.buy)
    }
  }
}

private func bigNumber(_ text: String, color: Color = Palette.buy) -> some View {
  Text(text)
    .font(.system(size: 54, weight: .bold, design: .rounded).monospacedDigit())
    .foregroundStyle(color)
    .contentTransition(.numericText())
    .lineLimit(1)
    .minimumScaleFactor(0.5)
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
                  Capsule().fill(selected == index ? Palette.buy : .white.opacity(0.5))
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
