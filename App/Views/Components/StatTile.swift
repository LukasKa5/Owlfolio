import SwiftUI

/// One number in a grid of them, the way Stocks and the best finance apps lay it out: a symbol, the number in one size
/// shared by every tile, its name, and an optional line under it, like today's percentage or what's missing. Tiles in a
/// row always match in height.
struct StatTile: View {
  var title: LocalizedStringKey
  var value: String
  var systemImage: String
  var tint: Color
  /// A short line under the name, like "-1.9 %" or "Add what you paid", in `detailTint`.
  var detail: String? = nil
  var detailTint: Color? = nil

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Image(systemName: systemImage)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(tint)
        .frame(height: 22, alignment: .leading)
      // Never cut off. A range, like the 52-week one, carries on to a second line after its dash; a single number
      // stays whole on one line, shrinking a little if it must, so a currency sign never ends up alone below it.
      let isRange = value.contains("–")
      Text(value)
        .font(.title3.bold().monospacedDigit())
        .lineLimit(isRange ? 2 : 1)
        .minimumScaleFactor(isRange ? 0.85 : 0.6)
        .fixedSize(horizontal: false, vertical: isRange)
        .padding(.top, 2)
      Text(title)
        .font(.caption.weight(.medium))
        .foregroundStyle(Palette.secondaryText)
        .lineLimit(detail == nil ? 2 : 1, reservesSpace: detail == nil)
        .dipwiseScale(0.8)
      if let detail {
        Text(detail)
          .font(.caption.weight(.semibold).monospacedDigit())
          .foregroundStyle(detailTint ?? Palette.secondaryText)
          .lineLimit(1)
          .dipwiseScale(0.8)
      }
    }
    .padding(16)
    // Fills the height its row gives it, so tiles side by side always match.
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .cardStyle(cornerRadius: 20)
    .accessibilityElement(children: .combine)
  }
}
