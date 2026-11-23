import SwiftUI

/// The one way the app offers Pro inside a screen: the green capsule with a small lock, the words, and a chevron, the
/// same as on every blurred Pro preview. Used wherever a list shows a taste and the rest is in Pro.
struct ProUnlockButton: View {
  var title: LocalizedStringKey = "Unlock with Pro"
  /// Stretches across its card, for the end of a list.
  var isWide = false
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 6) {
        Image(systemName: "lock.fill")
          .font(.caption.weight(.bold))
        Text(title)
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
        Image(systemName: "chevron.right")
          .font(.caption.weight(.heavy))
      }
      .font(.subheadline.weight(.bold))
      .foregroundStyle(Palette.onTint)
      .padding(.horizontal, 16)
      .padding(.vertical, 10)
      .frame(maxWidth: isWide ? .infinity : nil, minHeight: 40)
      .background(Palette.buy, in: .capsule)
      .contentShape(.capsule)
    }
    .buttonStyle(.plain)
    .dipwiseHoverLift()
    .accessibilityHint("Shows what Owlfolio Pro adds here.")
  }
}
