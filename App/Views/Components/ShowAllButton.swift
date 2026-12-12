import SwiftUI

/// The one way the app unfolds a long list: "Show All", then "Show Less". Never a count, so every list reads the same.
struct ShowAllButton: View {
  @Binding var isExpanded: Bool

  var body: some View {
    Button {
      withAnimation(.smooth) { isExpanded.toggle() }
    } label: {
      Label(isExpanded ? "Show Less" : "Show All", systemImage: isExpanded ? "chevron.up" : "chevron.down")
        .font(.subheadline.weight(.semibold))
        .frame(maxWidth: .infinity, minHeight: 44)
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .foregroundStyle(Palette.buy)
  }
}
