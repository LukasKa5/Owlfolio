import SwiftUI

struct ChangeBadge: View {
  var change: Double
  var caption: String? = nil
  var positiveColor: Color = Palette.green
  var negativeColor: Color = Palette.loss

  var body: some View {
    // On one line when it fits; at the largest text sizes the caption moves under the number, which never splits.
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 4) {
        value
        if let caption { Text(caption).lineLimit(1) }
      }
      VStack(alignment: .leading, spacing: 2) {
        value
        if let caption {
          Text(caption)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
    .font(.subheadline.weight(.semibold))
    .foregroundStyle(change >= 0 ? positiveColor : negativeColor)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: change.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())) + (caption.map { " \($0)" } ?? "")))
  }

  private var value: some View {
    HStack(spacing: 4) {
      Image(systemName: change >= 0 ? "arrow.up.right" : "arrow.down.right")
        .font(.caption.weight(.heavy))
        .contentTransition(.symbolEffect(.replace))
        .accessibilityHidden(true)
      Text(change, format: .percent.precision(.fractionLength(1)).sign(strategy: .always()))
        .monospacedDigit()
        .lineLimit(1)
        .fixedSize()
        .contentTransition(.numericText(value: change))
    }
  }
}
