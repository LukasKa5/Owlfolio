import SwiftUI

/// The pill switch from Home's chart (1D, 1W, 1M…) for any set of choices, so every period switch on a navy card
/// looks and feels the same.
struct PillPicker<Value: Hashable>: View {
  @Binding var selection: Value
  var options: [Value]
  var title: (Value) -> String

  var body: some View {
    HStack(spacing: 4) {
      ForEach(options, id: \.self) { option in
        let isSelected = option == selection
        Button {
          withAnimation(.snappy) { selection = option }
        } label: {
          Text(title(option))
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .dipwiseScale(0.7)
            // Height gives the 44-point target; the width is shared, so seven choices fit a narrow screen
            // (iPhone Duo's outer display) instead of pushing the whole page past its edges.
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(isSelected ? AnyShapeStyle(.white.opacity(0.18)) : AnyShapeStyle(.clear), in: .capsule)
            .contentShape(.rect)
        }
        .foregroundStyle(.primary)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
      }
    }
    .buttonStyle(.plain)
    .padding(3)
    .background(.quaternary.opacity(0.5), in: .capsule)
    .sensoryFeedback(.selection, trigger: selection)
  }
}
