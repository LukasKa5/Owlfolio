import SwiftUI

/// Where the price is against a plan, on a short price line: the zone or target level at one end, today's price as a
/// dot, and a dotted path between them pointing the way the price has to move. A single target level has its price and
/// today's under the two ends; a zone's band needs none, its plan already names both prices. Lower prices are on the left, so a buy waits to the left of the dot and a
/// sell to the right. Signals that aren't a price level (RSI, streaks, crossovers) end in a target symbol instead.
struct TargetRail: View {
  var rule: AlertRule
  var quote: Quote
  var isReached = false

  private var tint: Color { rule.kind.side.color }
  private var layout: RailLayout { RailLayout(rule: rule, quote: quote, isReached: isReached) }

  var body: some View {
    let layout = layout
    VStack(spacing: 5) {
      track(layout)
        .frame(height: 18)
      // A zone's own prices are in its plan's wording, so its band speaks for itself; a single level gets its price.
      if let trigger = layout.trigger, !rule.kind.isZone {
        RailLabels(centers: isReached ? [layout.dot] : [layout.targetCenter, layout.dot]) {
          if !isReached {
            Text(quote.formatted(trigger))
              .foregroundStyle(tint)
          }
          Text("Now \(quote.formatted(quote.price))")
            .foregroundStyle(isReached ? AnyShapeStyle(tint) : AnyShapeStyle(Palette.secondaryText))
        }
        .font(.caption.weight(.semibold).monospacedDigit())
        .lineLimit(1)
      }
    }
    .animation(.smooth, value: layout)
    .accessibilityHidden(true)
  }

  private func track(_ layout: RailLayout) -> some View {
    GeometryReader { geometry in
      let width = geometry.size.width
      let mid = geometry.size.height / 2
      let dotX = min(max(layout.dot * width, 8), width - 8)
      let edgeX = layout.edge * width
      ZStack(alignment: .topLeading) {
        Capsule()
          .fill(.quaternary)
          .frame(width: width, height: 4)
          .position(x: width / 2, y: mid)

        if let band = layout.band {
          RoundedRectangle(cornerRadius: 5)
            .fill(tint.opacity(isReached ? 0.4 : 0.2))
            .stroke(tint, lineWidth: 1.5)
            .frame(width: (band.upperBound - band.lowerBound) * width, height: 14)
            .position(x: (band.lowerBound + band.upperBound) / 2 * width, y: mid)
        } else if layout.trigger != nil {
          Capsule()
            .fill(tint)
            .frame(width: 4, height: 18)
            .position(x: edgeX, y: mid)
        } else {
          Image(systemName: isReached ? "checkmark.circle.fill" : "scope")
            .font(.callout.weight(.bold))
            .foregroundStyle(tint)
            .background(Palette.card, in: .circle)
            .position(x: width - 10, y: mid)
        }

        if !isReached {
          Path { path in
            path.move(to: CGPoint(x: dotX, y: mid))
            path.addLine(to: CGPoint(x: edgeX, y: mid))
          }
          .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.5, 5]))

          if abs(dotX - edgeX) > 48 {
            Image(systemName: layout.targetOnLeft ? "chevron.left" : "chevron.right")
              .font(.system(size: 9, weight: .heavy))
              .foregroundStyle(tint)
              .frame(width: 16, height: 16)
              .background(Palette.card, in: .circle)
              .position(x: (dotX + edgeX) / 2, y: mid)
          }
        }

        Circle()
          .fill(isReached ? AnyShapeStyle(tint) : AnyShapeStyle(.primary))
          .stroke(Palette.card, lineWidth: 2.5)
          .frame(width: 15, height: 15)
          .position(x: dotX, y: mid)
      }
    }
  }
}

/// Where everything sits along the rail, as fractions of its width.
private struct RailLayout: Equatable {
  var trigger: Double?
  var band: ClosedRange<Double>?
  /// The point the price has to reach.
  var edge: Double
  var dot: Double
  var targetOnLeft: Bool

  /// Under the zone's middle, or under the level.
  var targetCenter: Double { band.map { ($0.lowerBound + $0.upperBound) / 2 } ?? edge }

  init(rule: AlertRule, quote: Quote, isReached: Bool) {
    trigger = rule.triggerLevel(for: quote)
    targetOnLeft = trigger != nil && rule.triggersBelow
    let distance = isReached ? 0 : rule.distance(for: quote) ?? 0
    // A fifth of the price away or more fills the rail; small gaps are spread out so "almost there" still shows room.
    let reach = pow(min(distance / 0.2, 1), 0.7)

    // Laid out with the target on the left, then mirrored for targets on the right.
    var bandWidth: Double?
    var edge: Double
    if rule.kind.isZone, rule.upper > rule.lower, quote.price > 0 {
      let width = min(max((rule.upper - rule.lower) / quote.price / 0.2 * 0.8, 0.08), 0.3)
      bandWidth = width
      edge = width
    } else {
      edge = trigger == nil ? 0.05 : 0.02
    }
    var dot = edge + 0.05 + reach * (0.97 - edge - 0.05)
    if isReached {
      if let bandWidth, let depth = rule.zoneDepth(for: quote) { dot = (1 - depth) * bandWidth } else { dot = edge }
    }

    if targetOnLeft {
      band = bandWidth.map { 0...$0 }
      self.edge = edge
      self.dot = dot
    } else {
      band = bandWidth.map { (1 - $0)...1 }
      self.edge = 1 - edge
      self.dot = 1 - dot
    }
  }
}

/// Labels centered under points on the rail, kept inside it, with the second moved clear of the first.
private struct RailLabels: Layout {
  var centers: [Double]

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let height = subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
    return CGSize(width: proposal.width ?? 0, height: height)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
    func start(_ index: Int) -> CGFloat {
      let width = sizes[index].width
      return min(max(centers[index] * bounds.width - width / 2, 0), max(bounds.width - width, 0))
    }
    guard !subviews.isEmpty, centers.count >= subviews.count else { return }
    var starts = subviews.indices.map(start)
    if starts.count == 2 {
      if centers[1] >= centers[0] {
        starts[1] = max(starts[1], starts[0] + sizes[0].width + 10)
      } else {
        starts[1] = min(starts[1], starts[0] - sizes[1].width - 10)
      }
    }
    for index in subviews.indices {
      subviews[index].place(at: CGPoint(x: bounds.minX + starts[index], y: bounds.minY), proposal: .unspecified)
    }
  }
}
