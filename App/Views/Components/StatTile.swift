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
  /// A "?" in the corner, for a number that needs explaining.
  var info: HelpTopic? = nil

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .center) {
        Image(systemName: systemImage)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(tint)
        if let info {
          Spacer(minLength: 0)
          InfoButton(topic: info, compact: true)
        }
      }
      .frame(height: 22, alignment: .leading)
      // Never cut off, and every tile's number the same size whenever it fits: one line at full size, otherwise a
      // range wraps after its dash and a single number shrinks only as much as it must. A number never breaks apart.
      let shown = Self.keepingCurrencyAttached(value)
      let isRange = value.contains("–")
      ViewThatFits(in: .horizontal) {
        Text(shown).lineLimit(1).fixedSize()
        Text(shown)
          .lineLimit(isRange ? 2 : 1)
          .minimumScaleFactor(isRange ? 0.85 : 0.75)
          .fixedSize(horizontal: false, vertical: true)
      }
      .font(.title3.bold().monospacedDigit())
      .contentTransition(.numericText())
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
    .accessibilityElement(children: info == nil ? .combine : .contain)
  }

  /// Joins a currency sign or code to the number beside it with a non-breaking space, and digit groups to each other, so
  /// a number never breaks apart: a range wraps at its dash, and "29 202,75 €" never leaves the € alone on a line.
  static func keepingCurrencyAttached(_ value: String) -> String {
    value.replacing(/(\d)[ \u{00A0}\u{202F}](\d)/) { "\($0.1)\u{00A0}\($0.2)" }
      .replacing(/(\d)[ \u{202F}]%/) { "\($0.1)\u{00A0}%" }
      .replacing(/(\d)[ \u{202F}](\p{Sc}|[A-Z]{2,3}\$?)/) { "\($0.1)\u{00A0}\($0.2)" }
      .replacing(/(\p{Sc}|[A-Z]{2,3}\$?) (\d)/) { "\($0.1)\u{00A0}\($0.2)" }
  }
}
