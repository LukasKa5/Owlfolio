import SwiftUI

/// Blurs Pro-only content and invites the user to try what it does. In a list of locked rows only one row carries the
/// invitation (`prompt`), so the rest are just blurred instead of each stacking its own.
struct ProLockedModifier: ViewModifier {
  var isLocked: Bool
  var message: LocalizedStringKey
  var feature: LockedFeature
  var prompt = true
  @State private var tour: LockedFeature?

  func body(content: Content) -> some View {
    content
      .blur(radius: isLocked ? 9 : 0)
      .allowsHitTesting(!isLocked)
      .accessibilityHidden(isLocked)
      .overlay {
        if isLocked && prompt {
          VStack(spacing: 12) {
            Image(systemName: "lock.fill")
              .font(.title2)
              .foregroundStyle(Palette.amberText)
              .accessibilityHidden(true)
            Text(message)
              .font(.subheadline.weight(.semibold))
              .multilineTextAlignment(.center)
            Button("See How It Works") { tour = feature }
              .buttonStyle(.dipwisePrimary)
          }
          .padding(20)
          .frame(maxWidth: 300)
          .background(.regularMaterial, in: .rect(cornerRadius: 24))
        }
      }
      .dipwiseSheet(item: $tour) { ProFeatureTour(feature: $0) }
  }
}

extension View {
  func proLocked(_ isLocked: Bool, message: LocalizedStringKey, feature: LockedFeature, prompt: Bool = true) -> some View {
    modifier(ProLockedModifier(isLocked: isLocked, message: message, feature: feature, prompt: prompt))
  }
}
