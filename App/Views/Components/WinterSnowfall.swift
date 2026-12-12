import SwiftUI

/// Winter mode, for Pro members whose Dippy wears his Christmas hat. It lives only in the night sky of the portfolio
/// card on Home, where white snow shows and nothing else on screen is disturbed:
/// - snow falls behind the numbers, in three depths that sway as they fall, a few flakes catching the light;
/// - snow slowly settles on the chart line while the card is open (drawn by `InteractiveChart`'s `snowDepth`);
/// - every forty seconds or so, Santa's sleigh crosses the empty sky above the chart line (`SantaFlyover`), Rudolph's
///   nose glowing, trailing a few sparkles.
/// It never takes a tap, VoiceOver never sees it, and with Reduce Motion or Low Power Mode it holds still.
struct WinterHeroScene: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

  var body: some View {
    Group {
      if reduceMotion || isLowPower {
        // A still winter night: a dusting of flakes, no motion.
        Canvas { context, size in WinterSky.drawSnow(in: &context, size: size, time: 0) }
      } else {
        TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
          Canvas { context, size in
            let t = timeline.date.timeIntervalSinceReferenceDate
            WinterSky.drawSnow(in: &context, size: size, time: t)
          }
        }
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
    .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
      isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    }
  }
}

extension View {
  /// The portfolio card's winter: falling snow and Santa behind its content, while Dippy wears his Christmas hat.
  func winterHeroScene(_ isOn: Bool, cornerRadius: CGFloat = 28) -> some View {
    background {
      if isOn {
        WinterHeroScene()
          .clipShape(.rect(cornerRadius: cornerRadius))
          .transition(.opacity)
      }
    }
    .animation(.smooth(duration: 1.2), value: isOn)
  }
}

/// Santa's sleigh crossing the chart's empty sky, right to left, about every forty seconds. Put it over the chart.
struct SantaFlyover: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    if !reduceMotion && !ProcessInfo.processInfo.isLowPowerModeEnabled {
      TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
        Canvas { context, size in
          WinterSky.drawSleigh(in: &context, size: size, time: timeline.date.timeIntervalSinceReferenceDate)
        }
      }
      .allowsHitTesting(false)
      .accessibilityHidden(true)
    }
  }
}

/// Whether winter mode is on: Pro, and Dippy wearing his Christmas hat.
enum WinterMode {
  static func isOn(outfit: String, isPro: Bool) -> Bool {
    isPro && outfit == DippyOutfit.christmasHat.rawValue
  }
}

/// The drawing, worked out from the time alone, so it costs nothing between frames.
enum WinterSky {
  struct Flake {
    var x, offset, speed, size, sway, swaySpeed, phase, opacity: Double
    var twinkles: Bool
  }

  /// Far, middle and near flakes; few near ones, so the card never feels busy.
  static let layers: [(count: Int, size: ClosedRange<Double>, speed: ClosedRange<Double>, opacity: Double, blur: Double)] = [
    (26, 1.4...2.2, 12...20, 0.55, 0),
    (14, 2.4...3.4, 20...30, 0.75, 0.3),
    (5, 4.2...6.0, 32...44, 0.6, 1.4),
  ]

  static let flakes: [[Flake]] = {
    var random = SnowRandom(seed: 1224)
    return layers.map { layer in
      (0..<layer.count).map { _ in
        Flake(x: .random(in: 0...1, using: &random), offset: .random(in: 0...1, using: &random),
              speed: .random(in: layer.speed, using: &random), size: .random(in: layer.size, using: &random),
              sway: .random(in: 4...14, using: &random), swaySpeed: .random(in: 0.3...0.7, using: &random),
              phase: .random(in: 0...(2 * .pi), using: &random), opacity: layer.opacity * .random(in: 0.7...1, using: &random),
              twinkles: .random(in: 0...1, using: &random) < 0.18)
      }
    }
  }()

  static func drawSnow(in context: inout GraphicsContext, size: CGSize, time t: Double) {
    for (index, layer) in flakes.enumerated() {
      context.drawLayer { layerContext in
        if layers[index].blur > 0 { layerContext.addFilter(.blur(radius: layers[index].blur)) }
        for flake in layer {
          let travel = size.height + 24
          let y = (flake.offset * travel + t * flake.speed).truncatingRemainder(dividingBy: travel) - 12
          let x = flake.x * size.width + sin(t * flake.swaySpeed + flake.phase) * flake.sway
          // A few flakes catch the light now and then.
          let glint = flake.twinkles ? 0.55 + 0.45 * max(0, sin(t * 2.4 + flake.phase * 3)) : 1
          let rect = CGRect(x: x - flake.size / 2, y: y - flake.size / 2, width: flake.size, height: flake.size)
          layerContext.fill(Path(ellipseIn: rect), with: .color(.white.opacity(flake.opacity * glint)))
        }
      }
    }
  }

  /// Santa crosses from right to left on a gentle arc high in the card, about every forty seconds.
  static func drawSleigh(in context: inout GraphicsContext, size: CGSize, time t: Double) {
    let cycle = 42.0, flight = 9.0
    let local = (t + 30).truncatingRemainder(dividingBy: cycle)   // the first pass comes about ten seconds in
    guard local < flight else { return }
    let p = local / flight
    let unit = min(1.6, max(1.1, size.width / 240))
    let x = size.width + 60 * unit - p * (size.width + 190 * unit)
    // High in the chart, where the line leaves room for Dippy, rising a little as he goes.
    let y = 18 * unit + sin(p * .pi) * -6 + sin(p * .pi * 6) * 1.5
    // Fades in and out at the edges of the sky.
    let alpha = min(1, min(p, 1 - p) * 8)

    // A short trail of sparkles behind the sleigh.
    for k in 1...9 {
      let back = Double(k) * 9 * unit
      let sparkle = 0.5 + 0.5 * sin(t * 9 + Double(k) * 1.7)
      let r = (1.6 - Double(k) * 0.12) * unit
      let point = CGPoint(x: x + 46 * unit + back, y: y + 4 * unit + sin(p * .pi * 6 + Double(k)) * 2 + Double(k) * 0.6)
      context.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2)),
                   with: .color(Brand.amber.opacity(alpha * sparkle * (1 - Double(k) / 10))))
    }

    var sleigh = context
    sleigh.opacity = alpha
    sleigh.translateBy(x: x, y: y)
    sleigh.scaleBy(x: unit, y: unit)
    drawTeam(in: &sleigh, time: t)
  }

  /// Two moonlit white reindeer, Rudolph leading, pulling Santa's sleigh in the red of Dippy's hat, facing left.
  private static func drawTeam(in context: inout GraphicsContext, time t: Double) {
    let white = GraphicsContext.Shading.color(.white)
    let gallop = sin(t * 10)
    for (index, dx) in [0.0, 17].enumerated() {
      let bob = (index == 0 ? gallop : -gallop) * 1.2
      var deer = context
      deer.translateBy(x: dx, y: bob)
      // Body, neck and head.
      deer.fill(Path(roundedRect: CGRect(x: 3, y: 2, width: 11, height: 4.6), cornerRadius: 2.3), with: white)
      deer.fill(Path { $0.move(to: CGPoint(x: 4, y: 3)); $0.addLine(to: CGPoint(x: 1.5, y: -1.5)); $0.addLine(to: CGPoint(x: 3.5, y: -2)); $0.addLine(to: CGPoint(x: 6, y: 2.5)) }, with: white)
      deer.fill(Path(ellipseIn: CGRect(x: -1.6, y: -3.4, width: 4.6, height: 3)), with: white)
      // Antlers.
      deer.stroke(Path { path in
        path.move(to: CGPoint(x: 2, y: -3)); path.addLine(to: CGPoint(x: 3, y: -6.5)); path.addLine(to: CGPoint(x: 5, y: -7.5))
        path.move(to: CGPoint(x: 3, y: -5.2)); path.addLine(to: CGPoint(x: 1.2, y: -6.6))
      }, with: white, style: StrokeStyle(lineWidth: 0.8, lineCap: .round))
      // Legs, mid-gallop.
      let reach = 2.2 * (index == 0 ? gallop : -gallop)
      deer.stroke(Path { path in
        path.move(to: CGPoint(x: 5, y: 6)); path.addLine(to: CGPoint(x: 3 - reach, y: 9.5))
        path.move(to: CGPoint(x: 12, y: 6)); path.addLine(to: CGPoint(x: 14 + reach, y: 9.5))
      }, with: white, style: StrokeStyle(lineWidth: 1, lineCap: .round))
      // Rudolph leads, nose glowing.
      if index == 0 {
        deer.fill(Path(ellipseIn: CGRect(x: -2.6, y: -2.6, width: 2.2, height: 2.2)), with: .color(Color(red: 1, green: 0.32, blue: 0.3)))
      }
    }
    // Reins from the team to the sleigh.
    context.stroke(Path { $0.move(to: CGPoint(x: 13, y: 4)); $0.addQuadCurve(to: CGPoint(x: 38, y: 6), control: CGPoint(x: 26, y: 8)) },
                   with: .color(.white.opacity(0.7)), lineWidth: 0.6)
    // The sleigh in the red of Dippy's own Christmas hat, trimmed in its white fur, on a curled white runner.
    let red = GraphicsContext.Shading.color(Color(red: 0.86, green: 0.13, blue: 0.17))
    let fur = GraphicsContext.Shading.color(Color(red: 0.86, green: 0.9, blue: 0.95))
    context.stroke(Path { path in
      path.move(to: CGPoint(x: 36, y: 8)); path.addQuadCurve(to: CGPoint(x: 39, y: 11), control: CGPoint(x: 35, y: 11))
      path.addLine(to: CGPoint(x: 57, y: 11)); path.addQuadCurve(to: CGPoint(x: 58.5, y: 8.5), control: CGPoint(x: 59, y: 10.5))
    }, with: white, style: StrokeStyle(lineWidth: 1, lineCap: .round))
    // Santa behind the sleigh's front: his coat, his face and beard, and his hat with its pom-pom.
    context.fill(Path(roundedRect: CGRect(x: 43.5, y: -2, width: 8, height: 7), cornerRadius: 3), with: red)
    context.fill(Path(ellipseIn: CGRect(x: 44.5, y: -6.2, width: 5, height: 5)), with: .color(Color(red: 1, green: 0.84, blue: 0.72)))
    context.fill(Path(ellipseIn: CGRect(x: 44, y: -3.6, width: 5.4, height: 4.2)), with: fur)
    context.fill(Path { path in
      path.move(to: CGPoint(x: 44.2, y: -5.2)); path.addQuadCurve(to: CGPoint(x: 50.2, y: -5.2), control: CGPoint(x: 47.5, y: -10.5))
      path.closeSubpath()
    }, with: red)
    context.fill(Path { path in
      path.move(to: CGPoint(x: 47, y: -8.6)); path.addQuadCurve(to: CGPoint(x: 52.6, y: -6.4), control: CGPoint(x: 51.5, y: -10))
      path.addLine(to: CGPoint(x: 51.8, y: -5.8)); path.closeSubpath()
    }, with: red)
    context.fill(Path(roundedRect: CGRect(x: 43.8, y: -5.8, width: 6.8, height: 1.5), cornerRadius: 0.75), with: fur)
    context.fill(Path(ellipseIn: CGRect(x: 51.6, y: -7.2, width: 2.2, height: 2.2)), with: fur)
    // His sack of gifts in Dippy's amber, a ribbon at its neck.
    context.fill(Path(ellipseIn: CGRect(x: 50, y: -3.5, width: 7, height: 7)), with: .color(Brand.amber))
    context.fill(Path(roundedRect: CGRect(x: 52.4, y: -4.6, width: 2.2, height: 1.6), cornerRadius: 0.8), with: .color(Brand.amber.opacity(0.85)))
    // The sleigh's body in front of them.
    context.fill(Path { path in
      path.move(to: CGPoint(x: 38, y: 2.5)); path.addLine(to: CGPoint(x: 53, y: 2.5)); path.addLine(to: CGPoint(x: 55.5, y: -1.5))
      path.addQuadCurve(to: CGPoint(x: 57.5, y: 0), control: CGPoint(x: 57.5, y: -2.5))
      path.addLine(to: CGPoint(x: 56, y: 8.5)); path.addLine(to: CGPoint(x: 41, y: 8.5))
      path.addQuadCurve(to: CGPoint(x: 38, y: 2.5), control: CGPoint(x: 37, y: 7.5))
    }, with: red)
    context.stroke(Path { path in
      path.move(to: CGPoint(x: 38.5, y: 2.6)); path.addLine(to: CGPoint(x: 53, y: 2.6)); path.addLine(to: CGPoint(x: 55.5, y: -1.4))
    }, with: fur, style: StrokeStyle(lineWidth: 1.1, lineCap: .round, lineJoin: .round))
  }
}

/// The same flakes on every launch, so the snow looks designed rather than random.
private struct SnowRandom: RandomNumberGenerator {
  private var state: UInt64
  init(seed: UInt64) { state = seed }
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}
