import SwiftUI

/// The size of the one big number on a card: a portfolio's value, a stock's price, an overlap, a hit rate. The same
/// everywhere so no screen shouts louder than Home, and it grows with the user's text size, shrinking only to fit.
struct HeroNumber: ViewModifier {
  @ScaledMetric(relativeTo: .largeTitle) private var size = 40.0

  func body(content: Content) -> some View {
    content
      .font(.system(size: size, weight: .bold, design: .rounded).monospacedDigit())
      .lineLimit(1)
      .minimumScaleFactor(0.5)
  }
}

extension View {
  func heroNumber() -> some View { modifier(HeroNumber()) }
}
