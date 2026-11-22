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

      // The way down: a smooth curve from today's price to the middle of the zone, drawn as far as `progress`.
      let start = CGPoint(x: size.width * historyWidth, y: y(points.last ?? zone.upperBound))
      let end = CGPoint(x: size.width * 0.9, y: y((zone.lowerBound + zone.upperBound) / 2))
      let control1 = CGPoint(x: start.x + (end.x - start.x) * 0.45, y: start.y)
      let control2 = CGPoint(x: start.x + (end.x - start.x) * 0.55, y: end.y)
      var future = Path()
      future.move(to: start)
      future.addCurve(to: end, control1: control1, control2: control2)
      let t = max(0, min(1, progress))
      if t > 0 {
        context.stroke(future.trimmedPath(from: 0, to: t), with: .color(Brand.mint),
                       style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
      }

      // The price now, riding the tip of the line.
      func bezier(_ t: Double) -> CGPoint {
        let u = 1 - t
        let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
        return CGPoint(x: a * start.x + b * control1.x + c * control2.x + d * end.x,
                       y: a * start.y + b * control1.y + c * control2.y + d * end.y)
      }
      let dot = bezier(t)
      let inside = t >= 0.98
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
