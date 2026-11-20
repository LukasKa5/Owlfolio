import SwiftUI

struct StatTile: View {
  var title: LocalizedStringKey
  var value: String
  var systemImage: String
  var tint: Color

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Image(systemName: systemImage)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(tint)
      Text(value)
        .font(.title3.bold())
        .monospacedDigit()
        .fitsNumber()
      // Two lines reserved for every label, so every tile in a grid is exactly the same size.
      Text(title)
        .font(.caption.weight(.medium))
        .foregroundStyle(Palette.secondaryText)
        .lineLimit(2, reservesSpace: true)
        .dipwiseScale(0.8)
    }
    .padding(16)
    // Fills the height its row gives it, so tiles side by side always match.
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .cardStyle(cornerRadius: 20)
    .accessibilityElement(children: .combine)
  }
}
