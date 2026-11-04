import SwiftUI

/// A row of cards. iPhone and iPad swipe through it sideways; on the Mac a sideways scroll fights the trackpad and
/// carries the page away, so the cards wrap into a grid instead.
struct CardShelf<Content: View>: View {
  var cardWidth: CGFloat = 220
  @ViewBuilder var content: Content

  var body: some View {
    #if os(macOS)
    LazyVGrid(columns: [GridItem(.adaptive(minimum: cardWidth), spacing: 12)], spacing: 12) {
      content
    }
    #else
    ScrollView(.horizontal) {
      HStack(spacing: 12) {
        content
      }
    }
    .scrollIndicators(.hidden)
    .scrollClipDisabled()
    #endif
  }
}
