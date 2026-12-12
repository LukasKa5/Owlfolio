import Charts
import SwiftUI

/// The intro's last picture, drawn exactly like the chart where the person just set their zone: price labels down the
/// side, the stock's line, and the buy zone as a band with solid edges and its prices in green capsules. Then the
/// price carries on, day by day with the ups and downs of the stock's own moves, down into the zone, slowing as it
/// arrives. The moment it's inside, the price's dot turns mint, the zone brightens and soft rings ripple out from it.
struct AllSetChart: View, Animatable {
  var story: AllSetStory
  var zone: ClosedRange<Double>
  /// How far into the coming days the line has reached, in days. Fractional while it glides: the chart is animated
  /// frame by frame through this number, so the line and the price's dot always move together.
  var revealed: Double
  var format: (Double) -> String

  var animatableData: Double {
    get { revealed }
    set { revealed = newValue }
  }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  /// The line's points as (day, price), ending part way between two days while it glides.
  private var points: [(x: Double, y: Double)] {
    var result: [(x: Double, y: Double)] = story.history.enumerated().map { (x: Double($0.offset), y: $0.element) }
    let reached = min(max(revealed, 0), Double(story.future.count))
    let whole = Int(reached)
    for (index, price) in story.future.prefix(whole).enumerated() {
      result.append((x: Double(story.history.count + index), y: price))
    }
    let part = reached - Double(whole)
    if part > 0, whole < story.future.count, let last = result.last {
      let next = story.future[whole]
      result.append((x: last.x + part, y: last.y + (next - last.y) * part))
    }
    return result
  }
  private var tip: (x: Double, y: Double) { points.last ?? (x: 0, y: zone.upperBound) }
  private var isInside: Bool { revealed >= Double(story.future.count) - 0.001 && tip.y <= zone.upperBound }

  var body: some View {
    Chart {
      RectangleMark(yStart: .value("Low", zone.lowerBound), yEnd: .value("High", zone.upperBound))
        .foregroundStyle(Palette.buy.opacity(isInside ? 0.42 : 0.25))
      RuleMark(y: .value("Low", zone.lowerBound))
        .foregroundStyle(Palette.buy)
        .lineStyle(StrokeStyle(lineWidth: 2))
      RuleMark(y: .value("High", zone.upperBound))
        .foregroundStyle(Palette.buy)
        .lineStyle(StrokeStyle(lineWidth: 2))
    }
    .chartXScale(domain: 0...(story.history.count + story.future.count))
    .chartYScale(domain: domain)
    .chartXAxis(.hidden)
    .chartYAxis {
      AxisMarks(position: .leading, values: .automatic(desiredCount: 5)) { value in
        AxisGridLine()
        AxisValueLabel {
          if let level = value.as(Double.self) { Text(format(level)) }
        }
      }
    }
    .chartOverlay { proxy in
      GeometryReader { geometry in
        if let plot = proxy.plotFrame {
          let frame = geometry[plot]
          let yLower = (proxy.position(forY: zone.lowerBound) ?? 0) + frame.minY
          let yUpper = (proxy.position(forY: zone.upperBound) ?? 0) + frame.minY
          // The zone's prices in the same capsules as the handles the person dragged, the lower one stepping left
          // when the zone is narrow.
          let crowded = abs(yLower - yUpper) < 30
          // The price line and its dot, drawn here rather than as chart marks so they move together frame by frame
          // as the line glides; the line stays the stock's white, and only the dot turns mint in the zone.
          let located = points.compactMap { point in
            proxy.position(for: (x: point.x, y: point.y)).map { CGPoint(x: frame.minX + $0.x, y: frame.minY + $0.y) }
          }
          Path { path in path.addLines(located) }
            .stroke(.white.opacity(0.85), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
          if let end = located.last {
            Circle()
              .fill(isInside ? Brand.mint : .white)
              .frame(width: isInside ? 13 : 11, height: isInside ? 13 : 11)
              .position(end)
          }
          capsule(format(zone.upperBound))
            .position(x: frame.maxX - 58, y: yUpper)
          capsule(format(zone.lowerBound))
            .position(x: crowded ? frame.maxX - 170 : frame.maxX - 58, y: yLower)
          // Mint rings ripple out from the price as it lands in the zone.
          if isInside, !reduceMotion, let tipPoint = proxy.position(for: (x: tip.x, y: tip.y)) {
            ForEach(0..<2, id: \.self) { ring in
              Circle()
                .stroke(Brand.mint, lineWidth: 2)
                .frame(width: 16, height: 16)
                .keyframeAnimator(initialValue: 0.0, repeating: true) { content, phase in
                  let t = (phase + Double(ring) * 0.5).truncatingRemainder(dividingBy: 1)
                  content.scaleEffect(1 + t * 2).opacity(0.9 * (1 - t))
                } keyframes: { _ in
                  LinearKeyframe(1.0, duration: 1.6)
                }
                .position(x: frame.minX + tipPoint.x, y: frame.minY + tipPoint.y)
                .allowsHitTesting(false)
            }
          }
        }
      }
    }
    .animation(.smooth(duration: 0.8), value: isInside)
    // The glide itself is drawn frame by frame above; the chart mustn't animate it a second time.
    .animation(nil, value: revealed)
    .accessibilityHidden(true)
  }

  private var domain: ClosedRange<Double> {
    let all = story.history + story.future + [zone.lowerBound, zone.upperBound]
    let low = all.min() ?? 0
    let high = all.max() ?? 1
    let pad = max((high - low) * 0.12, high * 0.01)
    return (low - pad)...(high + pad)
  }

  private func capsule(_ text: String) -> some View {
    Text(text)
      .font(.caption.bold().monospacedDigit())
      .lineLimit(1)
      .fixedSize()
      .foregroundStyle(Palette.onTint)
      .padding(.horizontal, 9)
      .padding(.vertical, 5)
      .background(Palette.buy, in: .capsule)
      .shadow(color: .black.opacity(0.15), radius: 3, y: 1)
  }
}

/// The prices the intro's last picture tells its story with: the stock's real recent closes, then the days ahead, a
/// random walk with the stock's own daily swings that ends just inside the top of the zone. When today's price is
/// already in the zone, the past is an example walk with the same swings that stays above it, so the picture always
/// starts outside the zone and comes down into it.
struct AllSetStory: Equatable {
  var history: [Double]
  var future: [Double]

  init(closes: [Double], price: Double, zone: ClosedRange<Double>, days: Int = 16) {
    let real = closes.count > 10 ? Array(closes.suffix(64)) : []
    let sigma = Self.dailySwing(real)
    let entry = zone.upperBound - (zone.upperBound - zone.lowerBound) * 0.15
    if let last = real.last, last > zone.upperBound {
      history = real
    } else {
      // An example past that keeps above the zone, ending a few of the stock's daily swings over it.
      let start = zone.upperBound * (1 + max(0.04, sigma * 4))
      history = Self.walk(count: 48, from: start, sigma: sigma, backwards: true, above: zone.upperBound * (1 + sigma))
    }
    future = Self.bridge(from: history.last ?? zone.upperBound * 1.05, to: entry, steps: days, sigma: sigma,
                         above: zone.upperBound)
  }

  /// How much the price typically moves in a day, from its closes, held to a believable range.
  private static func dailySwing(_ closes: [Double]) -> Double {
    guard closes.count > 2 else { return 0.018 }
    let returns = zip(closes.dropFirst(), closes).map { log($0 / $1) }
    let mean = returns.reduce(0, +) / Double(returns.count)
    let variance = returns.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(returns.count - 1)
    return min(max(sqrt(variance), 0.008), 0.04)
  }

  /// A seeded random walk with daily moves of `sigma`, staying above `floor`. Backwards, it ends on `start` (the
  /// past leading up to today); otherwise it starts there.
  private static func walk(count: Int, from start: Double, sigma: Double, backwards: Bool, above floor: Double) -> [Double] {
    for seed in UInt64(1)...60 {
      var random = Seeded(seed: seed)
      var value = start
      var values = [start]
      for _ in 1..<count {
        // A gentle slide down toward today, so the past reads like a stock drifting lower.
        value *= exp(random.normal() * sigma + (backwards ? 0.002 : 0))
        values.append(value)
      }
      if values.allSatisfy({ $0 > floor }) { return backwards ? values.reversed() : values }
    }
    return Array(repeating: start, count: count)
  }

  /// A random walk from `start` that lands on `end` after `steps` days, with the stock's daily swings, staying above
  /// the zone until the very last day.
  private static func bridge(from start: Double, to end: Double, steps: Int, sigma: Double, above top: Double) -> [Double] {
    let a = log(start), b = log(end)
    for seed in UInt64(7)...120 {
      var random = Seeded(seed: seed)
      var walk = [0.0]
      for _ in 0..<steps { walk.append((walk.last ?? 0) + random.normal() * sigma) }
      let final = walk.last ?? 0
      let path = (1...steps).map { i -> Double in
        let t = Double(i) / Double(steps)
        // Pinned at both ends: the noise fades in and out, and the trend carries it from today's price to the zone.
        return exp(a + (b - a) * t + walk[i] - t * final)
      }
      if path.dropLast().allSatisfy({ $0 > top }) { return path }
    }
    return (1...steps).map { i in exp(a + (b - a) * Double(i) / Double(steps)) }
  }
}

/// Repeatable random numbers, so the picture is the same every time it plays.
private struct Seeded {
  var state: UInt64
  init(seed: UInt64) { state = seed &* 0x9E3779B97F4A7C15 }

  mutating func uniform() -> Double {
    state = state &* 6364136223846793005 &+ 1442695040888963407
    return Double(state >> 11) / Double(1 << 53)
  }

  /// A standard normal number (Box–Muller).
  mutating func normal() -> Double {
    let u = max(uniform(), 1e-12), v = uniform()
    return sqrt(-2 * log(u)) * cos(2 * .pi * v)
  }
}
