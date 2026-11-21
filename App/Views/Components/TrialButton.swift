import SwiftUI

/// The one button that starts Pro, wherever Pro is offered: big and green, saying exactly what happens. While the
/// Apple Account can still have the free week it reads "Try 7 Days for Free", with the terms right under it, as the
/// App Store asks; otherwise it simply offers Pro, so it never promises a trial that isn't there.
struct TrialButton: View {
  var action: () -> Void
  @Environment(SubscriptionManager.self) private var subscription

  var body: some View {
    VStack(spacing: 8) {
      Button(action: action) {
        Text(subscription.isTrialEligible ? "Try 7 Days for Free" : "Get Owlfolio Pro")
          .font(.title3.bold())
          .foregroundStyle(Palette.onTint)
          .multilineTextAlignment(.center)
          .padding(.horizontal, 20)
          .frame(maxWidth: .infinity, minHeight: 58)
          .background(Palette.buy, in: .capsule)
          .contentShape(.capsule)
      }
      .buttonStyle(.plain)
      Text(subscription.isTrialEligible ? "Then the yearly plan. Cancel anytime before it ends." : "Yearly or monthly. Cancel anytime.")
        .font(.footnote.weight(.medium))
        .foregroundStyle(.white.opacity(0.8))
        .multilineTextAlignment(.center)
    }
  }
}
