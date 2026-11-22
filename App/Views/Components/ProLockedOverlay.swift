import SwiftUI

/// Pro-only content as a teaser: the real content softly blurred and fading out, with one quiet invitation on top that
/// opens the feature's tour. The blurred content and the invitation share one frame, so the lock always fits inside the
/// card it's in, whatever the text size, and never spills over the cards around it. In a list of locked rows only one
/// row carries the invitation (`prompt`); the rest are just blurred.
struct ProLockedModifier: ViewModifier {
  var isLocked: Bool
  var message: LocalizedStringKey
  var feature: LockedFeature
  var prompt = true
  @State private var tour: LockedFeature?
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

  func body(content: Content) -> some View {
    Group {
      if isLocked {
        // The invitation at the top of the locked part, so it's seen first, however tall the content behind it.
        ZStack(alignment: .top) {
          content
            .blur(radius: reduceTransparency ? 12 : 7)
            .opacity(prompt ? 0.45 : 0.6)
            .mask {
              LinearGradient(colors: [.black, .black.opacity(prompt ? 0.15 : 0.5)], startPoint: .top, endPoint: .bottom)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
          if prompt { invitation }
        }
        .frame(maxWidth: .infinity)
        .clipShape(.rect(cornerRadius: 14))
      } else {
        content
      }
    }
    .dipwiseSheet(item: $tour) { ProFeatureTour(feature: $0) }
  }

  private var invitation: some View {
    Button { tour = feature } label: {
      VStack(spacing: 10) {
        Image(systemName: "lock.fill")
          .font(.callout.weight(.bold))
          .foregroundStyle(Palette.amberText)
          .frame(width: 36, height: 36)
          .background(Palette.amber.opacity(0.18), in: .circle)
        Text(message)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.primary)
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 5) {
          Text("Unlock with Pro")
          Image(systemName: "chevron.right")
            .font(.caption.weight(.heavy))
        }
        .font(.subheadline.weight(.bold))
        .foregroundStyle(Palette.onTint)
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .frame(minHeight: 40)
        .background(.tint, in: .capsule)
      }
      .padding(.vertical, 16)
      .padding(.horizontal, 12)
      .frame(maxWidth: .infinity)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(message))
    .accessibilityHint("Shows what Owlfolio Pro adds here.")
    .accessibilityAddTraits(.isButton)
  }
}

extension View {
  func proLocked(_ isLocked: Bool, message: LocalizedStringKey, feature: LockedFeature, prompt: Bool = true) -> some View {
    modifier(ProLockedModifier(isLocked: isLocked, message: message, feature: feature, prompt: prompt))
  }
}
