import SwiftUI

/// The one "opens something" chevron. Every tappable row and card in the app uses it, Settings and lists included (their
/// own fainter system chevron is hidden app-wide), so everything that opens something points the same way, in one
/// shade that reads clearly on light and dark cards alike.
struct DisclosureChevron: View {
  var body: some View {
    Image(systemName: "chevron.forward")
      .font(.footnote.weight(.bold))
      .foregroundStyle(Color.primary.opacity(0.6))
      .imageScale(.medium)
      .accessibilityHidden(true)
  }
}
