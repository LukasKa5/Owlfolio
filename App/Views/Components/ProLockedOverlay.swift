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
  /// A long locked list keeps the invitation near its top, where it's seen without scrolling.
  @State private var isTall = false

  func body(content: Content) -> some View {
    Group {
      if isLocked {
        // The invitation in the middle of what it unlocks, where the eye lands, the same on every card; on a long
        // list, near its top, so it's seen without scrolling.
        ZStack(alignment: isTall ? .top : .center) {
          content
            .proBlurred()
          if prompt { invitation.padding(.top, isTall ? 24 : 0) }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: Bool.self) { $0.size.height > 380 } action: { isTall = $0 }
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
        Text(message)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.primary)
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 6) {
          Image(systemName: "lock.fill")
            .font(.caption.weight(.bold))
          Text("Unlock with Pro")
          Image(systemName: "chevron.right")
            .font(.caption.weight(.heavy))
        }
        .font(.subheadline.weight(.bold))
        .foregroundStyle(Palette.onTint)
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .frame(minHeight: 40)
        .background(Palette.buy, in: .capsule)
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
  /// How every Pro preview looks behind its invitation, everywhere in the app: the same blur and the same fade, so
  /// one locked card never looks more hidden than another.
  func proBlurred() -> some View {
    modifier(ProBlur())
  }

  func proLocked(_ isLocked: Bool, message: LocalizedStringKey, feature: LockedFeature, prompt: Bool = true) -> some View {
    modifier(ProLockedModifier(isLocked: isLocked, message: message, feature: feature, prompt: prompt))
  }
}

private struct ProBlur: ViewModifier {
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

  func body(content: Content) -> some View {
    content
      .blur(radius: reduceTransparency ? 12 : 8)
      .opacity(0.5)
      .allowsHitTesting(false)
      .accessibilityHidden(true)
  }
}
