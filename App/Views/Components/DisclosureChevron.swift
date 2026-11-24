import SwiftUI

/// The one "opens something" chevron, drawn exactly like the one iOS puts on a List or Form row: the same symbol, size,
/// weight and tertiary color. Every tappable row and card in the app uses it, so a row in Settings and a card on Home
/// point the same way, in the same shade.
struct DisclosureChevron: View {
  var body: some View {
    Image(systemName: "chevron.forward")
      .font(.footnote.weight(.semibold))
      .foregroundStyle(.tertiary)
      .imageScale(.medium)
      .accessibilityHidden(true)
  }
}
