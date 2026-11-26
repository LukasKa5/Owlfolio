import SwiftUI

/// The top of every Pro tour: a small living scene that shows that one feature doing its job, with Dippy in it, on
/// the feature's own color. Nothing here is generic: the radar sweeps for signals, coins drop into months for
/// dividends, the likely paths fan out into your zone for odds, and so on.
struct ProFeatureHero: View {
  var feature: LockedFeature
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 60, paused: reduceMotion)) { timeline in
      // With Reduce Motion the scene rests on a finished moment instead of an empty first frame.
      let t = reduceMotion ? 4.2 : timeline.date.timeIntervalSinceReferenceDate
      scene(t)
    }
    .frame(height: 210)
    .frame(maxWidth: .infinity)
    .background {
      RoundedRectangle(cornerRadius: 28, style: .continuous)
        .fill(LinearGradient(colors: [feature.accent.opacity(0.28), feature.accent.opacity(0.06)], startPoint: .top, endPoint: .bottom))
        .overlay {
          RoundedRectangle(cornerRadius: 28, style: .continuous)
            .strokeBorder(feature.accent.opacity(0.25), lineWidth: 1)
        }
    }
    .clipShape(.rect(cornerRadius: 28, style: .continuous))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(feature.sceneDescription)
  }

  @ViewBuilder
  private func scene(_ t: Double) -> some View {
    switch feature {
    case .signals: RadarScene(t: t)
    case .profile: ProfileScene(t: t)
    case .income: IncomeScene(t: t)
    case .compare: RaceScene(t: t)
    case .dividends: CoinCalendarScene(t: t)
    case .risk: ShieldScene(t: t)
    case .crowd: LadderScene(t: t)
    case .investors: PodiumScene(t: t)
    case .odds: FanScene(t: t)
    case .backtest: ReplayScene(t: t)
    case .exposure: UnpackScene(t: t)
    }
  }
}

extension LockedFeature {
  /// Each feature's own color, so every tour feels like its own place.
  var accent: Color {
    switch self {
    case .signals, .compare, .odds, .crowd, .backtest: Brand.mint
    case .income, .dividends, .investors: Brand.amber
    case .risk: Brand.loss
    case .profile: Color(red: 0.62, green: 0.52, blue: 1)
    case .exposure: Color(red: 0.36, green: 0.72, blue: 1)
    }
  }

  /// What the scene shows, in one sentence, for VoiceOver and as the tour's subtitle.
  var sceneDescription: LocalizedStringKey {
    switch self {
    case .signals: "Dippy's radar sweeps your stocks and lights up the moment one gives a signal."
    case .profile: "Your investing habits, drawn as one shape: where you're strong and where you slip."
    case .income: "Your dividends grow year by year until they pay your monthly goal."
    case .compare: "Your portfolio and the market race side by side, so you see who's ahead."
    case .dividends: "Every dividend lands in the month it's paid, worked out from your shares."
    case .risk: "Watch a crash hit your portfolio before it happens, in real money."
    case .crowd: "The flock lines up at the prices where it plans to buy."
    case .investors: "The flock's best investors over 12 months, and what they hold."
    case .odds: "A hundred likely paths for the price, and how many reach your buy zone."
    case .backtest: "The past year replayed: every time the stock fell your dip size, Dippy buys the same amount."
    case .exposure: "Your ETFs unpack into the companies you really own."
    }
  }
}

// MARK: - Shared pieces

private func smoothstep(_ x: Double) -> Double {
  let x = min(1, max(0, x))
  return x * x * (3 - 2 * x)
}

/// Dippy, drawn small inside a scene.
private struct SceneOwl: View {
  var size: CGFloat
  var wings: Double = 0
  var look: CGSize = .zero
  var joy: Double = 0

  var body: some View {
    OwlMark(wingSpread: wings, lookOffset: look, joy: joy)
      .frame(width: size, height: size * 1.15)
  }
}

private extension Text {
  func sceneLabel(_ color: Color = .white, weight: Font.Weight = .bold) -> Text {
    font(.system(size: 11, weight: weight, design: .rounded)).foregroundColor(color)
  }
}

// MARK: - Signals: a radar sweeping your stocks

private struct RadarScene: View {
  var t: Double
  private let blips: [(angle: Double, radius: Double, label: String)] = [
    (0.6, 0.78, "NVDA · RSI 28"), (2.2, 0.55, "AAPL · golden cross"), (3.7, 0.86, "TSLA · volume ×3"), (5.1, 0.45, "AMD · MACD ↑"),
  ]

  var body: some View {
    GeometryReader { geometry in
      let size = geometry.size
      let c = CGPoint(x: size.width / 2, y: size.height / 2)
      let r = min(size.width, size.height) * 0.44
      let sweep = (t * 1.1).truncatingRemainder(dividingBy: 2 * .pi)
      ZStack {
        Canvas { context, _ in
          for k in 1...3 {
            let rr = r * Double(k) / 3
            context.stroke(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: rr * 2, height: rr * 2)), with: .color(.white.opacity(0.12)), lineWidth: 1)
          }
          var cross = Path()
          cross.move(to: CGPoint(x: c.x - r, y: c.y)); cross.addLine(to: CGPoint(x: c.x + r, y: c.y))
          cross.move(to: CGPoint(x: c.x, y: c.y - r)); cross.addLine(to: CGPoint(x: c.x, y: c.y + r))
          context.stroke(cross, with: .color(.white.opacity(0.08)), lineWidth: 1)
          // The sweep: a fading wedge behind the beam.
          for k in 0..<14 {
            let a0 = sweep - Double(k + 1) * 0.06, a1 = sweep - Double(k) * 0.06
            var wedge = Path()
            wedge.move(to: c)
            wedge.addArc(center: c, radius: r, startAngle: .radians(a0), endAngle: .radians(a1), clockwise: false)
            wedge.closeSubpath()
            context.fill(wedge, with: .color(Brand.mint.opacity(0.32 * (1 - Double(k) / 14))))
          }
          for blip in blips {
            let since = (sweep - blip.angle).truncatingRemainder(dividingBy: 2 * .pi)
            let age = since < 0 ? since + 2 * .pi : since
            let glow = exp(-age * 0.9)
            let p = CGPoint(x: c.x + cos(blip.angle) * r * blip.radius, y: c.y + sin(blip.angle) * r * blip.radius)
            let halo = 6 + 10 * glow
            context.fill(Path(ellipseIn: CGRect(x: p.x - halo, y: p.y - halo, width: halo * 2, height: halo * 2)), with: .color(Brand.mint.opacity(0.25 * glow)))
            context.fill(Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)), with: .color(Brand.mint.opacity(0.35 + 0.65 * glow)))
            if glow > 0.08 {
              // The label goes toward the side with room, so it never runs off the card.
              let onRight = p.x < size.width - 130
              context.opacity = min(1, glow * 1.6)
              context.draw(Text(blip.label).sceneLabel(), at: CGPoint(x: p.x + (onRight ? 10 : -10), y: p.y - 12), anchor: onRight ? .leading : .trailing)
              context.opacity = 1
            }
          }
        }
        SceneOwl(size: 38, look: CGSize(width: cos(sweep) * 2.5, height: sin(sweep) * 1.5))
          .position(c)
      }
    }
  }
}

// MARK: - Profile: your investor DNA as one shape

private struct ProfileScene: View {
  var t: Double
  private let traits: [(String, Double)] = [("Patience", 0.82), ("Discipline", 0.64), ("Timing", 0.52), ("Calm", 0.9), ("Spread", 0.38)]

  var body: some View {
    GeometryReader { geometry in
      let size = geometry.size
      let c = CGPoint(x: size.width * 0.36, y: size.height * 0.53)
      let r = min(size.width * 0.5, size.height) * 0.34
      let grow = smoothstep(t.truncatingRemainder(dividingBy: 7) / 1.8)
      let pulse = 0.5 + 0.5 * sin(t * 2)
      ZStack {
        Canvas { context, _ in
          let n = traits.count
          func point(_ i: Int, _ v: Double) -> CGPoint {
            let a = -Double.pi / 2 + Double(i) * 2 * .pi / Double(n)
            return CGPoint(x: c.x + cos(a) * r * v, y: c.y + sin(a) * r * v)
          }
          for ring in 1...4 {
            var web = Path()
            for i in 0...n { let p = point(i % n, Double(ring) / 4); i == 0 ? web.move(to: p) : web.addLine(to: p) }
            context.stroke(web, with: .color(.white.opacity(0.1)), lineWidth: 1)
          }
          var shape = Path()
          for i in 0...n { let p = point(i % n, traits[i % n].1 * grow); i == 0 ? shape.move(to: p) : shape.addLine(to: p) }
          context.fill(shape, with: .color(Color(red: 0.62, green: 0.52, blue: 1).opacity(0.35)))
          context.stroke(shape, with: .color(Color(red: 0.75, green: 0.68, blue: 1)), style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
          for i in 0..<n {
            let p = point(i, traits[i].1 * grow)
            let weakest = i == 4
            let dot = weakest ? 4 + 2 * pulse : 4
            context.fill(Path(ellipseIn: CGRect(x: p.x - dot, y: p.y - dot, width: dot * 2, height: dot * 2)), with: .color(weakest ? Brand.amber : .white))
            let label = point(i, 1.22)
            context.draw(Text(traits[i].0).sceneLabel(weakest ? Brand.amber : .white.opacity(0.85)), at: label)
          }
        }
        // Dippy points out the blind spot.
        VStack(spacing: 4) {
          Text("Blind spot:\none stock is\n40% of you")
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 8).padding(.vertical, 6)
            .background(.white.opacity(0.12), in: .rect(cornerRadius: 10))
            .opacity(grow)
          SceneOwl(size: 44, look: CGSize(width: -3, height: 1))
        }
        .position(x: size.width * 0.83, y: size.height * 0.55)
      }
    }
  }
}

// MARK: - Income: dividends growing to your goal

private struct IncomeScene: View {
  var t: Double
  private let years = [0.08, 0.16, 0.27, 0.42, 0.62, 0.86, 1.0]

  var body: some View {
    GeometryReader { geometry in
      let size = geometry.size
      let left = 28.0, right = size.width - 28, bottom = size.height - 30, top = 54.0
      let loop = t.truncatingRemainder(dividingBy: 8)
      let shown = min(Double(years.count), loop / 0.55)
      let slot = (right - left) / Double(years.count)
      let goalY = bottom - (bottom - top) * 1.0
      let reached = shown >= Double(years.count)
      ZStack {
        Canvas { context, _ in
          var goal = Path()
          goal.move(to: CGPoint(x: left, y: goalY)); goal.addLine(to: CGPoint(x: right, y: goalY))
          context.stroke(goal, with: .color(Brand.amber.opacity(0.8)), style: StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
          context.draw(Text("Goal · $1,000 a month").sceneLabel(Brand.amber), at: CGPoint(x: left, y: goalY - 12), anchor: .leading)
          for (i, v) in years.enumerated() {
            let grow = smoothstep(shown - Double(i))
            let h = (bottom - top) * v * grow
            let x = left + slot * Double(i) + slot * 0.18
            let w = slot * 0.64
            // A column of coins.
            let coins = max(1, Int(h / 7))
            for k in 0..<coins where h > 2 {
              let y = bottom - Double(k + 1) * min(7, h / Double(coins))
              context.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: 6), cornerRadius: 3), with: .color(Brand.amber.opacity(0.55 + 0.45 * Double(k % 2))))
            }
            context.draw(Text("'\(27 + i * 2)").sceneLabel(.white.opacity(0.7), weight: .semibold), at: CGPoint(x: x + w / 2, y: bottom + 14))
          }
        }
        // Dippy rides the tallest column up and cheers when it reaches the goal.
        let lastGrow = smoothstep(shown - Double(years.count - 1))
        SceneOwl(size: 34, wings: reached ? 0.6 + 0.4 * sin(t * 8) : 0, joy: reached ? 1 : 0)
          .position(x: left + slot * (Double(years.count) - 0.5), y: bottom - (bottom - top) * lastGrow - 22)
      }
    }
  }
}

// MARK: - Compare: you and the market racing

private struct RaceScene: View {
  var t: Double

  private func you(_ x: Double) -> Double { x * 0.82 + 0.05 * sin(x * 11) + 0.03 * sin(x * 23) }
  private func market(_ x: Double) -> Double { x * 0.62 + 0.04 * sin(x * 9 + 1) }

  var body: some View {
    GeometryReader { geometry in
      let size = geometry.size
      let left = 24.0, right = size.width - 46, bottom = size.height - 28, top = 36.0
      let p = smoothstep(t.truncatingRemainder(dividingBy: 7) / 4.5)
      let point = { (f: (Double) -> Double, x: Double) -> CGPoint in
        CGPoint(x: left + (right - left) * x, y: bottom - (bottom - top) * f(x))
      }
      ZStack {
        Canvas { context, _ in
          // The finish line.
          for k in 0..<10 {
            let y = top - 10 + Double(k) * (bottom - top + 10) / 10
            context.fill(Path(CGRect(x: right + 8 + Double(k % 2) * 6, y: y, width: 6, height: (bottom - top + 10) / 10)), with: .color(.white.opacity(0.5)))
          }
          for (f, color, width) in [(market, Color.white.opacity(0.75), 2.5), (you, Brand.mint, 3.5)] as [((Double) -> Double, Color, Double)] {
            var line = Path()
            let steps = 60
            for k in 0...steps {
              let x = Double(k) / Double(steps) * p
              k == 0 ? line.move(to: point(f, x)) : line.addLine(to: point(f, x))
            }
            context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
          }
          let m = point(market, p)
          context.fill(Path(ellipseIn: CGRect(x: m.x - 4, y: m.y - 4, width: 8, height: 8)), with: .color(.white))
          // Labels trail the lines once there's room behind them, and lead them at the start.
          let early = m.x < size.width * 0.4
          context.draw(Text("S&P 500 +\(Int(market(p) * 17))%").sceneLabel(.white.opacity(0.85)),
                       at: CGPoint(x: m.x + (early ? 8 : -8), y: m.y + 14), anchor: early ? .leading : .trailing)
          let y = point(you, p)
          context.draw(Text("You +\(Int(you(p) * 17))%").sceneLabel(Brand.mint),
                       at: CGPoint(x: y.x + (early ? 20 : -22), y: y.y - 8), anchor: early ? .leading : .trailing)
        }
        SceneOwl(size: 30, wings: 0.3 + 0.3 * sin(t * 10), look: CGSize(width: 3, height: 0))
          .position(point(you, p))
          .offset(y: -12)
      }
    }
  }
}

// MARK: - Dividends: coins landing in their months

private struct CoinCalendarScene: View {
  var t: Double
  private let amounts = [42, 18, 96, 44, 21, 104, 46, 19, 112, 48, 22, 121]

  var body: some View {
    GeometryReader { geometry in
      let size = geometry.size
      let cols = 6, rows = 2
      let gap = 8.0, sideInset = 18.0, topInset = 58.0
      let cellW = (size.width - sideInset * 2 - gap * Double(cols - 1)) / Double(cols)
      let cellH = (size.height - topInset - 16 - gap) / Double(rows)
      let beat = t * 1.6
      let current = Int(beat) % 12
      let fall = beat - floor(beat)
      let months = Calendar.current.shortMonthSymbols
      let rect = { (i: Int) -> CGRect in
        CGRect(x: sideInset + Double(i % cols) * (cellW + gap), y: topInset + Double(i / cols) * (cellH + gap), width: cellW, height: cellH)
      }
      let total = (0...current).reduce(0) { $0 + amounts[$1] }
      ZStack {
        Canvas { context, _ in
          for i in 0..<12 {
            let r = rect(i)
            let filled = i < current || (i == current && fall > 0.7)
            context.fill(Path(roundedRect: r, cornerRadius: 10), with: .color(filled ? Brand.amber.opacity(0.28) : .white.opacity(0.07)))
            context.draw(Text(months[i]).sceneLabel(.white.opacity(0.7), weight: .semibold), at: CGPoint(x: r.midX, y: r.minY + 11))
            if filled {
              context.draw(Text("$\(amounts[i])").sceneLabel(Brand.amber), at: CGPoint(x: r.midX, y: r.maxY - 12))
            }
          }
          // This month's coin, dropping in from Dippy.
          let target = rect(current)
          let start = CGPoint(x: size.width - 40, y: 24)
          let e = smoothstep(fall / 0.7)
          let x = start.x + (target.midX - start.x) * e
          let y = start.y + (target.midY - start.y) * e - sin(e * .pi) * 30
          if fall < 0.75 {
            context.fill(Path(ellipseIn: CGRect(x: x - 9, y: y - 9, width: 18, height: 18)), with: .color(Brand.amber))
            context.draw(Text("$").sceneLabel(Brand.owlInk), at: CGPoint(x: x, y: y))
          }
          context.draw(Text("This year: $\(total)").font(.system(size: 15, weight: .bold, design: .rounded)).foregroundColor(.white),
                       at: CGPoint(x: sideInset, y: 26), anchor: .leading)
        }
        SceneOwl(size: 34, wings: fall < 0.2 ? 0.6 : 0, look: CGSize(width: -3, height: 2))
          .position(x: size.width - 40, y: 30)
      }
    }
  }
}

// MARK: - Risk: Dippy shielding you from a crash

private struct ShieldScene: View {
  var t: Double

  var body: some View {
    GeometryReader { geometry in
      let size = geometry.size
      let depth = 0.3 + 0.2 * sin(t * 0.9)
      let fall = Int((depth * 100 / 1.0).rounded())
      let loss = Int((50_000 * 1.3 * depth / 1_000).rounded())
      let left = 20.0, right = size.width * 0.62, top = 40.0, bottom = size.height - 26
      ZStack {
        Canvas { context, _ in
          var line = Path()
          var area = Path()
          let steps = 60
          for k in 0...steps {
            let x = Double(k) / Double(steps)
            var v = 0.75 + 0.05 * sin(x * 19)
            if x > 0.55 { v -= depth * smoothstep((x - 0.55) / 0.18) * 1.4 }
            let p = CGPoint(x: left + (right - left) * x, y: top + (bottom - top) * (1 - v))
            k == 0 ? line.move(to: p) : line.addLine(to: p)
            k == 0 ? area.move(to: CGPoint(x: p.x, y: bottom)) : ()
            area.addLine(to: p)
          }
          area.addLine(to: CGPoint(x: right, y: bottom)); area.closeSubpath()
          context.fill(area, with: .linearGradient(Gradient(colors: [Brand.loss.opacity(0.35), Brand.loss.opacity(0)]), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: bottom)))
          context.stroke(line, with: .color(Brand.loss), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
          context.draw(Text("Market −\(fall)%").sceneLabel(Brand.loss), at: CGPoint(x: right, y: top - 12), anchor: .trailing)
        }
        VStack(spacing: 2) {
          ZStack {
            Image(systemName: "shield.fill")
              .font(.system(size: 64))
              .foregroundStyle(.white.opacity(0.14))
            SceneOwl(size: 40)
              .offset(y: 2)
          }
          Text("−$\(loss),000")
            .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
            .foregroundStyle(Brand.loss)
            .contentTransition(.numericText())
          Text("your portfolio")
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundStyle(.white.opacity(0.7))
        }
        .position(x: size.width * 0.81, y: size.height * 0.5)
      }
    }
  }
}

// MARK: - Crowd: the flock lined up on a price ladder

private struct LadderScene: View {
  var t: Double
  private let levels: [(price: String, owls: Int, inZone: Bool)] = [
    ("$230", 1, false), ("$220", 2, false), ("$210", 5, true), ("$200", 7, true), ("$190", 3, false), ("$180", 1, false),
  ]

  var body: some View {
    GeometryReader { geometry in
      let size = geometry.size
      let rowH = (size.height - 28) / Double(levels.count)
      ZStack(alignment: .topLeading) {
        // The crowd's buy zone.
        RoundedRectangle(cornerRadius: 10)
          .fill(Brand.mint.opacity(0.16))
          .overlay(alignment: .trailing) {
            Text("Crowd's buy zone")
              .font(.system(size: 11, weight: .bold, design: .rounded))
              .foregroundStyle(Brand.mint)
              .padding(.trailing, 10)
          }
          .frame(width: size.width - 28, height: rowH * 2)
          .offset(x: 14, y: 14 + rowH * 2)
        ForEach(levels.indices, id: \.self) { i in
          HStack(spacing: 10) {
            Text(levels[i].price)
              .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
              .foregroundStyle(.white.opacity(0.7))
              .frame(width: 38, alignment: .trailing)
            HStack(spacing: -4) {
              ForEach(0..<levels[i].owls, id: \.self) { k in
                SceneOwl(size: 18, look: CGSize(width: 2, height: 0))
                  .offset(y: -abs(sin(t * 3 + Double(k) * 0.7 + Double(i))) * (levels[i].inZone ? 3 : 1))
              }
            }
            Spacer(minLength: 0)
          }
          .frame(height: rowH)
          .offset(x: 14, y: 14 + rowH * Double(i))
        }
      }
    }
  }
}

// MARK: - Investors: the top of the flock on a podium

private struct PodiumScene: View {
  var t: Double
  private let places: [(rank: Int, height: Double, gain: String, medal: Color)] = [
    (2, 0.42, "+44%", Color(white: 0.82)), (1, 0.6, "+46%", Brand.amber), (3, 0.3, "+39%", Color(red: 0.85, green: 0.55, blue: 0.32)),
  ]

  var body: some View {
    GeometryReader { geometry in
      let size = geometry.size
      let rise = smoothstep(t.truncatingRemainder(dividingBy: 7) / 1.4)
      let width = min(96, (size.width - 60) / 3)
      HStack(alignment: .bottom, spacing: 10) {
        ForEach(places.indices, id: \.self) { i in
          let place = places[i]
          VStack(spacing: 4) {
            Text(place.gain)
              .font(.system(size: 14, weight: .bold, design: .rounded))
              .foregroundStyle(place.rank == 1 ? Brand.amber : .white)
              .opacity(rise)
            ZStack(alignment: .bottom) {
              SceneOwl(size: place.rank == 1 ? 40 : 32, wings: place.rank == 1 ? 0.35 + 0.35 * sin(t * 6) : 0,
                       joy: place.rank == 1 ? 1 : 0)
              Circle().fill(place.medal).frame(width: 12, height: 12).offset(y: 4)
            }
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .fill(.white.opacity(0.12 + 0.06 * Double(3 - place.rank)))
              .overlay(alignment: .top) {
                Text("\(place.rank)")
                  .font(.system(size: 20, weight: .heavy, design: .rounded))
                  .foregroundStyle(.white.opacity(0.85))
                  .padding(.top, 6)
              }
              .frame(width: width, height: max(8, (size.height - 90) * place.height * rise))
          }
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }
  }
}

// MARK: - Odds: a hundred likely paths fanning into your zone

private struct FanScene: View {
  var t: Double

  private static let paths: [[Double]] = {
    var seed: UInt64 = 7
    func next() -> Double {
      seed = seed &* 6364136223846793005 &+ 1442695040888963407
      return Double(seed >> 11) / Double(1 << 53)
    }
    return (0..<26).map { _ in
      var v = 0.0
      return (0..<30).map { _ in
        // A normal step from two uniforms (Box–Muller).
        let n = sqrt(-2 * log(max(1e-9, next()))) * cos(2 * .pi * next())
        v += n * 0.045
        return v
      }
    }
  }()

  var body: some View {
    GeometryReader { geometry in
      let size = geometry.size
      let today = size.width * 0.3, right = size.width - 18
      let mid = size.height * 0.4, scale = size.height * 0.42
      let zoneTop = mid + scale * 0.28, zoneBottom = mid + scale * 0.62
      let p = smoothstep(t.truncatingRemainder(dividingBy: 7) / 3.2)
      let hits = Self.paths.filter { path in path.contains { mid - $0 * scale >= zoneTop } }.count
      let shownHits = Int((Double(hits) / Double(Self.paths.count) * 100 * p).rounded())
      ZStack(alignment: .topLeading) {
        Canvas { context, _ in
          context.fill(Path(CGRect(x: today, y: zoneTop, width: right - today, height: zoneBottom - zoneTop)), with: .color(Brand.mint.opacity(0.16)))
          var edges = Path()
          edges.move(to: CGPoint(x: today, y: zoneTop)); edges.addLine(to: CGPoint(x: right, y: zoneTop))
          edges.move(to: CGPoint(x: today, y: zoneBottom)); edges.addLine(to: CGPoint(x: right, y: zoneBottom))
          context.stroke(edges, with: .color(Brand.mint.opacity(0.7)), lineWidth: 1.5)
          context.draw(Text("Your buy zone").sceneLabel(Brand.mint), at: CGPoint(x: right - 4, y: zoneBottom + 10), anchor: .trailing)
          // The past.
          var past = Path()
          func wave(_ k: Double) -> Double {
            let a: Double = 0.25 * sin(k * 0.5)
            let b: Double = 0.12 * sin(k * 1.7)
            return a + b
          }
          for k in 0...30 {
            let x: Double = 16 + (today - 16) * Double(k) / 30
            // Ends exactly on today's price.
            let offset: Double = (wave(Double(k)) - wave(30)) * scale * 0.5
            let y: Double = mid - offset
            if k == 0 { past.move(to: CGPoint(x: x, y: y)) } else { past.addLine(to: CGPoint(x: x, y: y)) }
          }
          context.stroke(past, with: .color(.white), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
          for path in Self.paths {
            let reaches = path.contains { mid - $0 * scale >= zoneTop }
            var line = Path()
            line.move(to: CGPoint(x: today, y: mid))
            let count = Int(Double(path.count) * p)
            for k in 0..<max(0, count) {
              line.addLine(to: CGPoint(x: today + (right - today) * Double(k + 1) / Double(path.count), y: mid - path[k] * scale))
            }
            context.stroke(line, with: .color(reaches ? Brand.mint.opacity(0.7) : .white.opacity(0.18)), lineWidth: 1.2)
          }
          context.fill(Path(ellipseIn: CGRect(x: today - 5, y: mid - 5, width: 10, height: 10)), with: .color(.white))
        }
        VStack(alignment: .trailing, spacing: 0) {
          Text("\(shownHits) of 100")
            .font(.system(size: 24, weight: .bold, design: .rounded).monospacedDigit())
            .foregroundStyle(Brand.mint)
          Text("likely paths reach your zone")
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundStyle(.white.opacity(0.8))
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.trailing, 16)
        .padding(.top, 12)
        SceneOwl(size: 30, look: CGSize(width: 3, height: 2))
          .position(x: today - 2, y: mid - 26)
      }
    }
  }
}

// MARK: - Backtest: the past year replayed, a buy at every dip

private struct ReplayScene: View {
  var t: Double

  private static let closes: [Double] = (0..<120).map { i in
    let d = Double(i)
    return 0.45 + d * 0.0028 + 0.09 * sin(d / 7) + 0.05 * sin(d / 2.6) - 0.16 * exp(-pow((d - 70) / 7, 2))
  }

  private static let buys: [Int] = {
    var high = closes[0], result: [Int] = []
    for (i, c) in closes.enumerated() {
      high = max(high, c)
      if c <= high - 0.08 { result.append(i); high = c }
    }
    return result
  }()

  var body: some View {
    GeometryReader { geometry in
      let size = geometry.size
      let left = 18.0, right = size.width - 18, top = 54.0, bottom = size.height - 18
      let loop = t.truncatingRemainder(dividingBy: 8)
      let shown = Int(Double(Self.closes.count - 1) * smoothstep(loop / 5))
      let point = { (i: Int) -> CGPoint in
        CGPoint(x: left + (right - left) * Double(i) / Double(Self.closes.count - 1), y: bottom - (bottom - top) * Self.closes[i])
      }
      let done = Self.buys.filter { $0 <= shown }.count
      ZStack(alignment: .topLeading) {
        Canvas { context, _ in
          var line = Path()
          for i in 0...shown { i == 0 ? line.move(to: point(i)) : line.addLine(to: point(i)) }
          context.stroke(line, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
          for i in Self.buys where i <= shown {
            let p = point(i)
            let age = Double(shown - i)
            let ring = 6 + min(14, age * 0.8)
            context.stroke(Path(ellipseIn: CGRect(x: p.x - ring, y: p.y - ring, width: ring * 2, height: ring * 2)),
                           with: .color(Brand.mint.opacity(max(0, 0.6 - age * 0.04))), lineWidth: 2)
            context.fill(Path(ellipseIn: CGRect(x: p.x - 5, y: p.y - 5, width: 10, height: 10)), with: .color(Brand.mint))
          }
        }
        VStack(alignment: .leading, spacing: 0) {
          Text("\(done) dips bought")
            .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
            .foregroundStyle(Brand.mint)
            .contentTransition(.numericText())
          Text("the same amount, every 10% fall")
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundStyle(.white.opacity(0.8))
        }
        .padding(.leading, 16)
        .padding(.top, 12)
        SceneOwl(size: 28, wings: Self.buys.contains(where: { abs($0 - shown) < 3 }) ? 0.8 : 0.1, look: CGSize(width: 3, height: 1))
          .position(point(shown))
          .offset(y: -18)
      }
    }
  }
}

// MARK: - Exposure: your ETF unpacking into companies

private struct UnpackScene: View {
  var t: Double
  private let companies: [(String, Double)] = [("Apple", 0.92), ("NVIDIA", 0.88), ("Microsoft", 0.84), ("Amazon", 0.5), ("Meta", 0.36), ("Alphabet", 0.42)]

  var body: some View {
    GeometryReader { geometry in
      let size = geometry.size
      let open = smoothstep((t.truncatingRemainder(dividingBy: 7) - 0.6) / 1.6)
      let box = CGPoint(x: size.width * 0.2, y: size.height * 0.55)
      let cols = 2
      let tileW = min(124, (size.width * 0.6 - 8) / 2), tileH = 34.0
      ZStack {
        ForEach(companies.indices, id: \.self) { i in
          let target = CGPoint(x: size.width - 14 - tileW * 1.5 - 8 + Double(i % cols) * (tileW + 8),
                               y: size.height * 0.5 - tileH * 1.5 - 8 + Double(i / cols) * (tileH + 8) + tileH / 2)
          let delay = Double(i) * 0.08
          let e = smoothstep((open - delay) / (1 - 0.4))
          VStack(alignment: .leading, spacing: 4) {
            Text(companies[i].0)
              .font(.system(size: 12, weight: .bold, design: .rounded))
              .lineLimit(1)
              .minimumScaleFactor(0.8)
            // How much of you it is, as a share of the tile.
            Capsule().fill(Color(red: 0.36, green: 0.72, blue: 1)).frame(width: (tileW - 20) * companies[i].1, height: 4)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, 10)
          .frame(width: tileW, height: tileH)
          .background(.white.opacity(0.12), in: .rect(cornerRadius: 10, style: .continuous))
          .scaleEffect(0.4 + 0.6 * e)
          .opacity(e)
          .position(x: box.x + (target.x - box.x) * e, y: box.y + (target.y - box.y) * e)
        }
        VStack(spacing: 4) {
          SceneOwl(size: 34, wings: open > 0.05 && open < 0.6 ? 0.7 : 0, look: CGSize(width: 3 * open, height: 0))
          RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color(red: 0.36, green: 0.72, blue: 1).opacity(0.35))
            .overlay {
              VStack(spacing: 0) {
                Text("VOO")
                  .font(.system(size: 16, weight: .heavy, design: .rounded))
                Text("your ETF")
                  .font(.system(size: 10, weight: .semibold, design: .rounded))
                  .foregroundStyle(.white.opacity(0.75))
              }
            }
            .frame(width: 80, height: 58)
            .rotation3DEffect(.degrees(open * 18), axis: (x: 1, y: 0, z: 0))
        }
        .position(x: box.x, y: box.y)
      }
    }
  }
}
