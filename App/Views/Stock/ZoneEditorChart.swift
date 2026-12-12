import Charts
import SwiftUI

/// A price chart where the user drags handles to set a buy or sell zone, or a single level.
/// The chart follows the zone while it's dragged: it zooms out as a handle heads for an edge and back in as it returns.
struct ZoneEditorChart: View {
  var values: [Double]
  var side: TradeSide
  @Binding var lower: Double
  /// Nil for single-level alerts.
  var upper: Binding<Double>?
  var crowdZone: ClosedRange<Double>?
  var format: (Double) -> String
  /// Shows a hand dragging the top handle, right on it, until the person has tried it. Used by the intro.
  var showsCoachHand = false

  @State private var domain: ClosedRange<Double>?
  @State private var dragStart: (lower: Double, upper: Double)?
  /// The scale when a drag began. The finger is read against it for the whole drag, so the chart can grow and shrink
  /// live underneath without the price under the finger jumping around.
  @State private var dragDomain: ClosedRange<Double>?
  /// The zone while a finger moves it. Only the chart redraws during the drag; the form around it gets the new zone
  /// when the finger lifts, so dragging stays smooth however much the screen shows.
  @State private var liveLower: Double?
  @State private var liveUpper: Double?
  /// True while any finger is on a handle or the band. A drag the scroll view takes over never calls onEnded, but this
  /// always resets, so the zone is handed over and nothing half-dragged stays behind.
  @GestureState private var isDragging = false

  private var tint: Color { side.color }
  private var lowerValue: Double { liveLower ?? lower }
  private var upperValue: Double { liveUpper ?? upper?.wrappedValue ?? lowerValue }
  private var currentDomain: ClosedRange<Double> { domain ?? initialDomain }

  /// Which half-percent notch each handle sits on.
  private var hapticStep: Int {
    let notch = max((values.last ?? 100) * 0.005, 0.0001)
    return Int((lowerValue / notch).rounded()) * 100_000 + Int((upperValue / notch).rounded())
  }

  /// Whether today's price sits inside the zone (or past the single level).
  private var containsPrice: Bool {
    guard let price = values.last else { return false }
    return (lowerValue...max(lowerValue, upperValue)).contains(price)
  }

  var body: some View {
    Chart { marks }
      .chartYScale(domain: currentDomain)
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
          editorOverlay(proxy: proxy, geometry: geometry)
        }
        .coordinateSpace(.named("zoneEditor"))
      }
      // Haptics like a fine dial: a light tick every half percent of the price, the same feel on a $5 stock as on a
      // $1,000 one, and a firmer click the moment a handle crosses today's price (the zone now holds it).
      .sensoryFeedback(.selection, trigger: hapticStep)
      .sensoryFeedback(.impact(weight: .medium, intensity: 0.9), trigger: containsPrice) { old, new in old != new }
      .onAppear { domain = initialDomain }
      .onChange(of: isDragging) { _, dragging in
        if !dragging { finishDrag() }
      }
      .accessibilityElement()
      .accessibilityLabel(upper == nil ? "Price level" : "Price zone")
      .accessibilityValue(upper == nil ? format(lowerValue) : "\(format(lowerValue)) to \(format(upperValue))")
      .accessibilityAdjustableAction { direction in
        let step = (values.last ?? 100) * 0.005
        let delta = max(direction == .increment ? step : -step, minimumPrice - lower)
        lower = round(lower + delta)
        upper?.wrappedValue = round(upperValue + delta)
        followZone()
      }
  }

  @ChartContentBuilder
  private var marks: some ChartContent {
    if let crowdZone {
      RectangleMark(yStart: .value("Low", crowdZone.lowerBound), yEnd: .value("High", crowdZone.upperBound))
        .foregroundStyle(tint.opacity(0.12))
        .annotation(position: .overlay, alignment: .leading) {
          Text("Crowd")
            .font(.caption2.bold())
            .foregroundStyle(tint)
            .padding(.leading, 4)
        }
    }
    if upper != nil {
      RectangleMark(yStart: .value("Low", lowerValue), yEnd: .value("High", upperValue))
        .foregroundStyle(tint.opacity(0.25))
    }
    ForEach(Array(values.enumerated()), id: \.offset) { index, value in
      LineMark(x: .value("Session", index), y: .value("Price", value))
        .foregroundStyle(.primary.opacity(0.8))
        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
        .interpolationMethod(.monotone)
    }
    RuleMark(y: .value("Lower", lowerValue))
      .foregroundStyle(tint)
      .lineStyle(StrokeStyle(lineWidth: 2, dash: upper == nil ? [5, 4] : []))
    if upper != nil {
      RuleMark(y: .value("Upper", upperValue))
        .foregroundStyle(tint)
        .lineStyle(StrokeStyle(lineWidth: 2))
    }
  }

  @ViewBuilder
  private func editorOverlay(proxy: ChartProxy, geometry: GeometryProxy) -> some View {
    if let plotFrame = proxy.plotFrame {
      let frame: CGRect = geometry[plotFrame]
      let yLower: CGFloat = clampY((proxy.position(forY: lowerValue) ?? 0) + frame.minY, frame: frame)
      let yUpper: CGFloat = clampY((proxy.position(forY: upperValue) ?? 0) + frame.minY, frame: frame)
      let handleX: CGFloat = frame.maxX - 58
      ZStack {
        if let dip = values.indices.dropLast().min(by: { values[$0] < values[$1] }),
           let position = proxy.position(for: (x: dip, y: values[dip])) {
          LivelyOwl(hopsOnTap: false)
            .frame(width: 30, height: 34)
            .position(x: frame.minX + position.x, y: frame.minY + position.y - 17)
            .allowsHitTesting(false)
        }
        if upper != nil {
          bandDragArea(proxy: proxy, frame: frame, yLower: yLower, yUpper: yUpper)
        }
        // When the zone is narrow the two labels would sit on top of each other: the lower one steps to the left.
        let crowded = upper != nil && abs(yLower - yUpper) < 36
        handle(label: format(lowerValue))
          .position(x: crowded ? handleX - 112 : handleX, y: yLower)
          .highPriorityGesture(handleDrag(proxy: proxy, frame: frame, isUpper: false))
        if upper != nil {
          handle(label: format(upperValue))
            .position(x: handleX, y: yUpper)
            .highPriorityGesture(handleDrag(proxy: proxy, frame: frame, isUpper: true))
        }
        // The fingertip sits on the handle itself, wherever the handle is on any screen size.
        Color.clear
          .frame(width: 1, height: 1)
          .overlay(alignment: .topLeading) {
            CoachHand(motion: .drag, isActive: showsCoachHand)
              .fixedSize()
          }
          .position(x: handleX + 14, y: upper == nil ? yLower : yUpper)
          .allowsHitTesting(false)
      }
    }
  }

  private func clampY(_ y: CGFloat, frame: CGRect) -> CGFloat {
    min(max(y, frame.minY + 12), frame.maxY - 12)
  }

  private func price(atY y: CGFloat, proxy: ChartProxy, frame: CGRect) -> Double? {
    // Read against the scale the drag started with, also beyond the chart's edges, so pulling past the top or bottom
    // keeps moving the zone while the chart zooms out to follow it.
    guard let scale = dragDomain, frame.height > 0 else { return proxy.value(atY: y - frame.minY, as: Double.self) }
    let span = scale.upperBound - scale.lowerBound
    return scale.upperBound - Double((y - frame.minY) / frame.height) * span
  }

  /// Fits the chart to the prices and the zone while the finger is still moving: it widens as the zone heads for an
  /// edge and settles back as it returns, frame by frame.
  private func followZone() {
    let fitted = initialDomain
    guard fitted != currentDomain else { return }
    withAnimation(.interactiveSpring(duration: 0.3)) { domain = fitted }
  }

  /// When a drag ends, the chart settles on the prices and the zone.
  private func fitToZone() {
    let fitted = initialDomain
    guard fitted != currentDomain else { return }
    withAnimation(.smooth(duration: 0.4)) { domain = fitted }
  }

  private func handleDrag(proxy: ChartProxy, frame: CGRect, isUpper: Bool) -> some Gesture {
    DragGesture(minimumDistance: 0, coordinateSpace: .named("zoneEditor"))
      .updating($isDragging) { _, state, _ in state = true }
      .onChanged { drag in
        if dragDomain == nil { dragDomain = currentDomain }
        guard let value = price(atY: drag.location.y, proxy: proxy, frame: frame) else { return }
        if isUpper {
          liveUpper = round(max(value, lowerValue + minimumGap))
        } else {
          liveLower = max(minimumPrice, round(upper == nil ? value : min(value, upperValue - minimumGap)))
        }
        followZone()
      }
      .onEnded { _ in finishDrag() }
  }

  /// Dragging the middle of the band moves the whole zone.
  private func bandDragArea(proxy: ChartProxy, frame: CGRect, yLower: CGFloat, yUpper: CGFloat) -> some View {
    let width: CGFloat = frame.width - 60
    let height: CGFloat = max(16, abs(yLower - yUpper))
    return Rectangle()
      .fill(.clear)
      .contentShape(.rect)
      .frame(width: width, height: height)
      .position(x: frame.minX + width / 2, y: (yLower + yUpper) / 2)
      .highPriorityGesture(
        DragGesture(coordinateSpace: .named("zoneEditor"))
          .updating($isDragging) { _, state, _ in state = true }
          .onChanged { drag in
            if dragStart == nil { dragStart = (lowerValue, upperValue) }
            if dragDomain == nil { dragDomain = currentDomain }
            guard let start = dragStart,
                  let from = price(atY: drag.startLocation.y, proxy: proxy, frame: frame),
                  let to = price(atY: drag.location.y, proxy: proxy, frame: frame) else { return }
            // Never let the zone slide below zero.
            let delta = max(to - from, minimumPrice - start.lower)
            liveLower = round(start.lower + delta)
            liveUpper = round(start.upper + delta)
            followZone()
          }
          .onEnded { _ in finishDrag() }
      )
  }

  /// Hands the dragged zone to the form once the finger lifts, or the drag is taken over, and settles the chart.
  private func finishDrag() {
    if let liveLower { lower = liveLower }
    if let liveUpper, upper != nil { upper?.wrappedValue = liveUpper }
    liveLower = nil
    liveUpper = nil
    dragStart = nil
    guard dragDomain != nil else { return }
    dragDomain = nil
    fitToZone()
  }

  private func handle(label: String) -> some View {
    Text(label)
      .font(.caption.bold().monospacedDigit())
      .lineLimit(1)
      .fixedSize()
      .foregroundStyle(Palette.onTint)
      .padding(.horizontal, 9)
      .padding(.vertical, 5)
      .background(tint, in: .capsule)
      .shadow(color: .black.opacity(0.15), radius: 3, y: 1)
      .frame(minWidth: 104, minHeight: 34)
      .contentShape(.rect)
      .accessibilityHidden(true)
  }

  private var minimumGap: Double { (values.last ?? 100) * 0.005 }
  private var minimumPrice: Double { (values.last ?? 1) >= 10 ? 0.05 : 0.001 }

  private var initialDomain: ClosedRange<Double> {
    let all = values + [lowerValue, upperValue] + [crowdZone?.lowerBound, crowdZone?.upperBound].compactMap { $0 }
    let low = all.min() ?? 0
    let high = all.max() ?? 1
    let pad = max((high - low) * 0.25, high * 0.03)
    return max(0, low - pad)...(high + pad)
  }

  private func round(_ value: Double) -> Double {
    let step: Double = value >= 1000 ? 1 : (value >= 10 ? 0.05 : 0.001)
    return (value / step).rounded() * step
  }
}
