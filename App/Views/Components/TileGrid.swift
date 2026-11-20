import SwiftUI

/// Tiles in columns where every tile in a row is exactly as tall as the tallest one, whatever its text, on any
/// device and at any text size. At the largest accessibility sizes the tiles stack in one column, so nothing is
/// squeezed or cut.
struct TileGrid<Content: View>: View {
  var columns = 2
  var spacing: CGFloat = 12
  @ViewBuilder var content: Content
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    EqualHeightGrid(columns: typeSize.isAccessibilitySize ? 1 : columns, spacing: spacing) {
      content
    }
  }
}

private struct EqualHeightGrid: Layout {
  var columns: Int
  var spacing: CGFloat

  private func columnWidth(_ width: CGFloat) -> CGFloat {
    max(0, (width - spacing * CGFloat(columns - 1)) / CGFloat(columns))
  }

  private func rowHeights(_ subviews: Subviews, columnWidth: CGFloat) -> [CGFloat] {
    stride(from: 0, to: subviews.count, by: columns).map { start in
      subviews[start..<min(start + columns, subviews.count)]
        .map { $0.sizeThatFits(ProposedViewSize(width: columnWidth, height: nil)).height }
        .max() ?? 0
    }
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.width ?? 360
    let heights = rowHeights(subviews, columnWidth: columnWidth(width))
    return CGSize(width: width, height: heights.reduce(0, +) + spacing * CGFloat(max(0, heights.count - 1)))
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    let width = columnWidth(bounds.width)
    let heights = rowHeights(subviews, columnWidth: width)
    var y = bounds.minY
    for (row, height) in heights.enumerated() {
      for column in 0..<columns {
        let index = row * columns + column
        guard index < subviews.count else { break }
        let x = bounds.minX + CGFloat(column) * (width + spacing)
        subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: width, height: height))
      }
      y += height + spacing
    }
  }
}
