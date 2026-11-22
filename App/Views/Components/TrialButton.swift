import SwiftUI

/// The one button that starts Pro wherever a feature offers it, built like the paywall's own button so the two read
/// as one. While the Apple Account can still have the free week it says "Try 7 Days for Free" and, under it, what
/// follows in the App Store's price; otherwise it simply offers Pro, so it never promises a trial that isn't there.
struct TrialButton: View {
  var action: () -> Void
  @Environment(SubscriptionManager.self) private var subscription

  var body: some View {
    VStack(spacing: 8) {
      Button(action: action) {
        Text(subscription.isTrialEligible ? "Try 7 Days for Free" : "Get Owlfolio Pro")
          .frame(maxWidth: .infinity)
          .padding(.vertical, 4)
      }
      .buttonStyle(.dipwisePrimary)
      .tint(Palette.buy)
      Text(terms)
        .font(.caption)
        .foregroundStyle(.white.opacity(0.75))
        .multilineTextAlignment(.center)
    }
  }

  private var terms: LocalizedStringKey {
    switch (subscription.isTrialEligible, subscription.yearlyPrice) {
    case (true, let price?): "Then \(price) a year. Cancel anytime."
    case (true, nil): "Then the yearly plan. Cancel anytime."
    default: "Yearly or monthly. Cancel anytime."
    }
  }
}
