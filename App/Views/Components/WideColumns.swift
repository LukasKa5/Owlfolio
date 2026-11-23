import SwiftUI

/// Uses a big Mac window properly: two columns once there's room, one everywhere else.
struct WideColumns<Leading: View, Trailing: View>: View {
  var spacing: CGFloat
  @ViewBuilder var leading: Leading
  @ViewBuilder var trailing: Trailing
  @State private var width: CGFloat = 0

  var body: some View {
    Group {
      #if os(macOS)
      if width >= 940 {
        HStack(alignment: .top, spacing: 28) {
          VStack(alignment: .leading, spacing: spacing) { leading }
            .frame(maxWidth: .infinity, alignment: .leading)
          VStack(alignment: .leading, spacing: spacing) { trailing }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
      } else {
        stacked
      }
      #else
      stacked
      #endif
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
  }

  private var stacked: some View {
    VStack(alignment: .leading, spacing: spacing) {
      leading
      trailing
    }
  }
}

extension View {
  /// A readable column, kept clear of the Mac's title bar.
  @ViewBuilder func dipwiseReadableColumn() -> some View {
    #if os(macOS)
    frame(maxWidth: 700).padding(.top, 14)
    #else
    frame(maxWidth: 700)
    #endif
  }

  /// The width of a screen's content: a readable column on iPhone and iPad, room for two columns on the Mac.
  func dipwiseContentWidth() -> some View {
    #if os(macOS)
    frame(maxWidth: 1280).frame(maxWidth: .infinity).padding(.top, 14)
    #else
    frame(maxWidth: 700).frame(maxWidth: .infinity).dipwiseNoSideScroll()
    #endif
  }

  /// Pins a scrolling screen's content to exactly the screen's width, so a page only ever moves up and down: anything a
  /// little too wide inside it can never make the whole page slide sideways.
  func dipwiseNoSideScroll() -> some View {
    #if os(macOS)
    self
    #else
    containerRelativeFrame(.horizontal)
    #endif
  }
}
