import SwiftUI

/// The intro's picture of how a buy zone works: the stock's recent prices, the zone as a slim mint band below today's
/// price, and, as `progress` runs from 0 to 1, the price line carrying on down into the band, the dot riding its tip
/// and lighting up once it's inside. The scale always shows the whole recent history, so the zone keeps its real size
/// instead of filling the picture.
struct ZoneStoryChart: View, Animatable {
  var values: [Double]
  var zone: ClosedRange<Double>
  var progress: Double

  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  /// How much of the width the past takes; the rest is the way down into the zone.
  private let historyWidth = 0.66

  var body: some View {
    Canvas { context, size in
      let points = values.isEmpty ? [zone.upperBound * 1.1] : values
      let low = min(points.min() ?? zone.lowerBound, zone.lowerBound)
      let high = max(points.max() ?? zone.upperBound, zone.upperBound)
      let pad = max((high - low) * 0.12, high * 0.01)
      let domain = (low - pad)...(high + pad)
      func y(_ value: Double) -> CGFloat {
        size.height * (1 - (value - domain.lowerBound) / (domain.upperBound - domain.lowerBound))
      }

      // The zone: a soft band with crisp edges, and its name inside.
      let band = CGRect(x: 0, y: y(zone.upperBound), width: size.width, height: max(6, y(zone.lowerBound) - y(zone.upperBound)))
      context.fill(Path(roundedRect: band, cornerRadius: 6), with: .color(Brand.mint.opacity(0.18 + 0.1 * progress)))
      for edge in [band.minY, band.maxY] {
        context.stroke(Path { $0.move(to: CGPoint(x: 0, y: edge)); $0.addLine(to: CGPoint(x: size.width, y: edge)) },
                       with: .color(Brand.mint.opacity(0.55)), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
      }

      // The past, in white.
      let step = size.width * historyWidth / CGFloat(max(points.count - 1, 1))
      var history = Path()
      for (index, value) in points.enumerated() {
        let point = CGPoint(x: CGFloat(index) * step, y: y(value))
        index == 0 ? history.move(to: point) : history.addLine(to: point)
      }
      context.stroke(history, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

      // What comes next, drawn like the past: a white price line with the small ups and downs real prices have,
      // drifting down to the zone (or, when the price is already in it, wandering inside it), as far as `progress`.
      let startValue = points.last ?? zone.upperBound
      let target = startValue <= zone.upperBound ? min(max(startValue, zone.lowerBound), zone.upperBound)
                                                 : Self.entryPrice(zone)
      let start = CGPoint(x: size.width * historyWidth, y: y(startValue))
      let end = CGPoint(x: size.width * 0.92, y: y(target))
      let wiggle = max(4, min(10, abs(band.height) * 0.35))
      var seed: UInt64 = 7
      func noise() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 33) / CGFloat(UInt32.max >> 1) * 2 - 1
      }
      let count = 22
      let path: [CGPoint] = (0...count).map { index in
        let t = CGFloat(index) / CGFloat(count)
        let eased = t * t * (3 - 2 * t)
        let taper = sin(.pi * t)
        let jitter = index == 0 || index == count ? 0 : noise() * wiggle * taper
        return CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * eased + jitter)
      }
      let reach = max(0, min(1, progress)) * CGFloat(count)
      let whole = Int(reach)
      var future = Path()
      future.move(to: start)
      for index in 1..<(whole + 1) where index <= count { future.addLine(to: path[index]) }
      var dot = path[min(whole, count)]
      if whole < count, reach > CGFloat(whole) {
        let a = path[whole], b = path[whole + 1], f = reach - CGFloat(whole)
        dot = CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)
        future.addLine(to: dot)
      }
      context.stroke(future, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

      // The price now, riding the tip of the line; mint once it's inside the zone.
      let inside = dot.y >= band.minY - 1 && dot.y <= band.maxY + 1 && progress > 0.98 || startValue <= zone.upperBound
      if inside {
        context.fill(Path(ellipseIn: CGRect(x: dot.x - 13, y: dot.y - 13, width: 26, height: 26)), with: .color(Brand.mint.opacity(0.3)))
      }
      context.fill(Path(ellipseIn: CGRect(x: dot.x - 6.5, y: dot.y - 6.5, width: 13, height: 13)), with: .color(inside ? Brand.mint : .white))
      context.stroke(Path(ellipseIn: CGRect(x: dot.x - 6.5, y: dot.y - 6.5, width: 13, height: 13)), with: .color(Brand.nightMiddle), lineWidth: 2.5)
    }
    .overlay(alignment: .topLeading) {
      GeometryReader { geometry in
        Text("Your buy zone")
          .font(.caption2.weight(.bold))
          .foregroundStyle(Brand.mint)
          .padding(.horizontal, 6)
          .position(x: 50, y: labelY(in: geometry.size.height))
      }
    }
    .accessibilityHidden(true)
  }

  /// Where a falling price first counts as inside the zone: just through its top edge, the way an alert really fires.
  static func entryPrice(_ zone: ClosedRange<Double>) -> Double {
    zone.upperBound - (zone.upperBound - zone.lowerBound) * 0.08
  }

  /// Just under the band's top edge, or above it when the band sits at the very bottom.
  private func labelY(in height: CGFloat) -> CGFloat {
    let points = values.isEmpty ? [zone.upperBound * 1.1] : values
    let low = min(points.min() ?? zone.lowerBound, zone.lowerBound)
    let high = max(points.max() ?? zone.upperBound, zone.upperBound)
    let pad = max((high - low) * 0.12, high * 0.01)
    let top = height * (1 - (zone.upperBound - (low - pad)) / ((high + pad) - (low - pad)))
    let bottom = height * (1 - (zone.lowerBound - (low - pad)) / ((high + pad) - (low - pad)))
    return bottom - top > 22 ? top + 10 : max(8, top - 9)
  }
}
