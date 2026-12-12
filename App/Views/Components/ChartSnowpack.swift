import SwiftUI

/// Winter mode's snow on the Home chart. Some of the falling flakes land on the line and stay there, so the snow
/// builds up where they land: thick on flat stretches, thin where the line is steep. Scrubbing knocks it off around the
/// finger, in clumps and a puff of powder that tumble down out of the chart, and the falling snow slowly covers the bare
/// stretch again. Everything is worked out as each frame is drawn, from the time alone, so nothing runs between frames.
final class ChartSnowpack {
  /// The chart's width in slices, each with its own depth of snow.
  static let bins = 64
  /// The deepest the snow gets, in points.
  static let maxDepth = 6.0

  struct Flake {
    var x: Double, born: Double, speed: Double, size: Double, phase: Double
  }

  struct Clump {
    var x: Double, y: Double, vx: Double, vy: Double, size: Double, born: Double, isPowder: Bool
  }

  private(set) var depth: [Double]
  private(set) var flakes: [Flake] = []
  private(set) var clumps: [Clump] = []
  private var nextFlake: Double?
  private var pendingKnocks: [(x: Double, time: Double)] = []
  private var random: UInt64 = 2412

  /// A flake lands about three times a second.
  private let interval = 0.32

  init(isFull: Bool = false) {
    var seed: UInt64 = 77
    depth = (0..<Self.bins).map { _ in
      seed = seed &* 6364136223846793005 &+ 1442695040888963407
      let noise = Double(seed >> 40) / Double(1 << 24)
      return isFull ? 4.6 + noise : 2.2 + noise
    }
  }

  /// Knocks the snow off around a point of the chart, 0 on the left to 1 on the right.
  func knock(at x: Double, time: Double) {
    pendingKnocks.append((x, time))
  }

  /// Brings the snow up to `time`: new flakes start falling, flakes that reach the line settle on it, knocked snow
  /// turns into clumps, and clumps that have fallen away are let go. `surface` is how far down the chart the line
  /// lies at a point from 0 to 1, in points.
  func advance(to time: Double, top: Double, surface: (Double) -> Double) {
    if nextFlake == nil { nextFlake = time + 0.6 }
    while let next = nextFlake, next <= time {
      flakes.append(Flake(x: 0.02 + 0.96 * roll(), born: next, speed: 34 + 16 * roll(), size: 2.6 + 1.3 * roll(), phase: roll() * 6.28))
      nextFlake = next + interval * (0.6 + 0.8 * roll())
    }
    flakes.removeAll { flake in
      let x = flakeX(flake, at: time)
      guard top + (time - flake.born) * flake.speed >= surface(x) - depthAt(x) else { return false }
      settle(at: x)
      return true
    }
    for knock in pendingKnocks { shake(at: knock.x, time: knock.time, surface: surface) }
    pendingKnocks.removeAll()
    clumps.removeAll { time - $0.born > 1.3 }
  }

  /// Where a flake is across the chart, swaying a little as it falls.
  func flakeX(_ flake: Flake, at time: Double) -> Double {
    flake.x + sin((time - flake.born) * 1.3 + flake.phase) * 0.012
  }

  /// The depth of snow at a point from 0 to 1, smoothly between slices.
  func depthAt(_ x: Double) -> Double {
    let position = min(Double(Self.bins) - 1, max(0, x * Double(Self.bins) - 0.5))
    let low = Int(position), high = min(Self.bins - 1, low + 1)
    let f = position - Double(low)
    return depth[low] * (1 - f) + depth[high] * f
  }

  /// One flake's worth of snow, mostly where it landed and a little either side.
  private func settle(at x: Double) {
    let center = Int(x * Double(Self.bins))
    for (offset, amount) in [(0, 0.7), (-1, 0.42), (1, 0.42), (-2, 0.15), (2, 0.15)] {
      let bin = center + offset
      guard depth.indices.contains(bin) else { continue }
      depth[bin] = min(Self.maxDepth, depth[bin] + amount)
    }
  }

  private func shake(at x: Double, time: Double, surface: (Double) -> Double) {
    let center = Int(x * Double(Self.bins))
    for bin in (center - 2)...(center + 2) where depth.indices.contains(bin) && depth[bin] > 0.5 {
      let removed = depth[bin] - 0.15
      depth[bin] = 0.15
      let bx = (Double(bin) + 0.5) / Double(Self.bins)
      let y = surface(bx) - removed * 0.6
      // A clump or two, heavier the deeper it lay, and a puff of powder that lifts before it falls.
      for _ in 0..<(1 + Int(removed / 2)) {
        clumps.append(Clump(x: bx + (roll() - 0.5) * 0.012, y: y, vx: (roll() - 0.5) * 50, vy: -18 * roll(),
                            size: 1.6 + removed * (0.4 + 0.25 * roll()), born: time, isPowder: false))
      }
      for _ in 0..<3 {
        clumps.append(Clump(x: bx + (roll() - 0.5) * 0.02, y: y - 1, vx: (roll() - 0.5) * 70, vy: -20 - 45 * roll(),
                            size: 0.9 + 0.8 * roll(), born: time, isPowder: true))
      }
    }
  }

  private func roll() -> Double {
    random = random &* 6364136223846793005 &+ 1442695040888963407
    return Double(random >> 40) / Double(1 << 24)
  }
}

/// Draws a `ChartSnowpack` along the chart's line: the snow lying on it, the flakes on their way down, the clumps
/// falling off. Put it in the chart's overlay, with the line's points in the overlay's space.
struct ChartSnowLayer: View {
  var snow: ChartSnowpack
  var points: [CGPoint]
  var plot: CGRect
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    Group {
      if reduceMotion || ProcessInfo.processInfo.isLowPowerModeEnabled {
        Canvas { context, _ in drawLying(in: &context) }
      } else {
        TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
          Canvas { context, _ in
            let t = timeline.date.timeIntervalSinceReferenceDate
            snow.advance(to: t, top: plot.minY - 8) { lineY(atFraction: $0) }
            drawLying(in: &context)
            drawFalling(in: &context, time: t)
          }
        }
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }

  private func x(_ fraction: Double) -> Double { plot.minX + fraction * plot.width }

  /// The line's height at a point across the chart, from 0 to 1.
  private func lineY(atFraction fraction: Double) -> Double {
    let px = x(fraction)
    guard let first = points.first, let last = points.last else { return plot.maxY }
    if px <= first.x { return first.y }
    if px >= last.x { return last.y }
    var low = 0, high = points.count - 1
    while high - low > 1 {
      let mid = (low + high) / 2
      if points[mid].x <= px { low = mid } else { high = mid }
    }
    let a = points[low], b = points[high]
    return a.y + (b.y - a.y) * (px - a.x) / max(b.x - a.x, 0.001)
  }

  /// Snow lying along the top of the line, a soft white ridge with a touch of blue shade under it, as if it had settled
  /// on a branch. It stays where the line is flat and slides off where it's steep.
  private func drawLying(in context: inout GraphicsContext) {
    guard points.count > 1 else { return }
    let shade = GraphicsContext.Shading.color(Color(red: 0.62, green: 0.74, blue: 0.9).opacity(0.5))
    let white = GraphicsContext.Shading.color(.white.opacity(0.96))
    for index in 1..<points.count {
      let a = points[index - 1], b = points[index]
      let dx = max(abs(b.x - a.x), 0.001)
      let flatness = max(0, 1 - abs(b.y - a.y) / dx / 1.4)
      let depth = snow.depthAt(((a.x + b.x) / 2 - plot.minX) / max(plot.width, 1))
      let width = depth * (0.25 + 0.75 * flatness)
      guard width > 0.4 else { continue }
      let lifted = (depth / 2 + 1.4) * (0.25 + 0.75 * flatness)
      var segment = Path()
      segment.move(to: CGPoint(x: a.x, y: a.y - lifted))
      segment.addLine(to: CGPoint(x: b.x, y: b.y - lifted))
      let style = StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
      context.stroke(segment.offsetBy(dx: 0, dy: 1), with: shade, style: style)
      context.stroke(segment, with: white, style: style)
    }
    // Lumps where the snow lies deepest, only on the flatter stretches.
    let step = max(1, points.count / 18)
    for index in stride(from: max(1, step / 2), to: points.count - 1, by: step) {
      let before = points[index - 1], after = points[index + 1], point = points[index]
      let flatness = max(0, 1 - abs(after.y - before.y) / max(abs(after.x - before.x), 0.001) / 1.4)
      let depth = snow.depthAt((point.x - plot.minX) / max(plot.width, 1))
      guard flatness > 0.5, depth > 2.5 else { continue }
      let seed = Double((index * 7919) % 97) / 97
      let r = depth * (0.4 + 0.35 * seed) * flatness
      let lift = depth / 2 + 1.4
      context.fill(Path(ellipseIn: CGRect(x: point.x - r * 1.4, y: point.y - lift - depth * 0.3 - r, width: r * 2.8, height: r * 1.7)),
                   with: white)
    }
  }

  private func drawFalling(in context: inout GraphicsContext, time t: Double) {
    // Flakes on their way to the line, fading in at the top of the chart.
    for flake in snow.flakes {
      let y = plot.minY - 8 + (t - flake.born) * flake.speed
      let fade = min(1, (y - plot.minY + 8) / 30)
      let px = x(snow.flakeX(flake, at: t))
      context.fill(Path(ellipseIn: CGRect(x: px - flake.size / 2, y: y - flake.size / 2, width: flake.size, height: flake.size)),
                   with: .color(.white.opacity(0.9 * fade)))
    }
    // Knocked-off snow tumbling down, fading as it goes.
    for clump in snow.clumps {
      let age = t - clump.born
      let px = x(clump.x) + clump.vx * age
      let py = clump.y + clump.vy * age + 0.5 * (clump.isPowder ? 260 : 520) * age * age
      let alpha = max(0, 1 - age / (clump.isPowder ? 0.8 : 1.2)) * (clump.isPowder ? 0.7 : 0.95)
      let r = clump.size * (1 - age * 0.25)
      let rect = CGRect(x: px - r, y: py - r * 0.8, width: r * 2, height: r * 1.6)
      context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(alpha)))
    }
  }
}
