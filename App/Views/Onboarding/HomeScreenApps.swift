import SwiftUI

/// An iPhone Home Screen page drawn in Owlfolio's own look: its two widgets among plain tiles in exactly the widgets'
/// navy, standing in for other apps. With iOS's large icons there are no names under anything, so the page reads as
/// one calm surface with Owlfolio's real icon as its one bright spot. The intro and the App Store's Home Screen image both draw it, so they always match.
///
/// The grid is the real one: a small widget is exactly two icons and the gap between them, across and down, and the
/// wide widget four across, so every icon lines up with the widgets above and beside it.
struct HomeScreenPage<Wide: View, Small: View>: View {
  /// The whole page with two rows of apps below the widgets and the Dock, for a full-screen image; the intro, which
  /// only shows the page's top, leaves them out.
  var showsWholePage = false
  @ViewBuilder var wide: Wide
  @ViewBuilder var small: Small

  private typealias Metrics = HomeScreenMetrics

  /// Owlfolio's icon and three plain tiles beside the small widget; the rest of the page is plain tiles too.
  private static var besideWidget: [HomeScreenApp] { [.owlfolio, .tile(1), .tile(2), .tile(3)] }
  private static var rows: [[HomeScreenApp]] { [(4...7).map { .tile($0) }, (8...11).map { .tile($0) }] }
  private static var dock: [HomeScreenApp] { (12...15).map { .tile($0) } }

  var body: some View {
    VStack(spacing: 0) {
      VStack(spacing: Metrics.gap) {
        wide
        HStack(alignment: .top, spacing: Metrics.gap) {
          small
          // Two rows of two icons fill exactly the small widget's square.
          VStack(spacing: Metrics.gap) {
            row(Array(Self.besideWidget.prefix(2)))
            row(Array(Self.besideWidget.suffix(2)))
          }
        }
        if showsWholePage {
          ForEach(Self.rows.indices, id: \.self) { index in
            row(Self.rows[index])
          }
        }
      }
      .frame(width: Metrics.wide)
      if showsWholePage {
        Spacer(minLength: 0)
        pageDots
        dockPlatter
      }
    }
    .accessibilityElement(children: .contain)
  }

  private func row(_ apps: [HomeScreenApp]) -> some View {
    HStack(spacing: Metrics.gap) {
      ForEach(apps) { app in
        HomeScreenIcon(app: app, size: Metrics.icon)
      }
    }
  }

  private var pageDots: some View {
    HStack(spacing: 8) {
      Circle().fill(.white).frame(width: 7, height: 7)
      Circle().fill(.white.opacity(0.4)).frame(width: 7, height: 7)
    }
    .padding(.vertical, 6)
    .padding(.horizontal, 12)
    .background(Glance.background.opacity(0.5), in: .capsule)
    .padding(.bottom, 16)
    .accessibilityHidden(true)
  }

  /// The Dock: one platter in the widgets' navy, see-through, holding four more apps.
  private var dockPlatter: some View {
    HStack(spacing: Metrics.gap) {
      ForEach(Self.dock) { app in
        HomeScreenIcon(app: app, size: Metrics.icon)
      }
    }
    .padding(16)
    .background {
      RoundedRectangle(cornerRadius: 38, style: .continuous)
        .fill(Glance.background.opacity(0.45))
        .overlay {
          RoundedRectangle(cornerRadius: 38, style: .continuous).strokeBorder(.white.opacity(0.12), lineWidth: 1)
        }
    }
    .padding(.bottom, 12)
  }
}

/// The Home Screen grid, in points: a small widget is two icons and a gap wide, a wide one four icons and three gaps.
enum HomeScreenMetrics {
  static let icon: CGFloat = 68
  static let gap: CGFloat = 22
  static let small: CGFloat = icon * 2 + gap
  static let wide: CGFloat = small * 2 + gap
}

/// One app on the Home Screen: Owlfolio's real icon, or a plain tile in the widgets' navy standing in for any app.
enum HomeScreenApp: Identifiable {
  case owlfolio
  case tile(Int)

  var id: Int {
    switch self {
    case .owlfolio: 0
    case .tile(let number): number
    }
  }
}

struct HomeScreenIcon: View {
  var app: HomeScreenApp
  var size: CGFloat

  private var corner: CGFloat { size * 0.225 }

  var body: some View {
    icon
      .frame(width: size, height: size)
      .shadow(color: .black.opacity(0.28), radius: 9, y: 4)
      .accessibilityHidden(true)
  }

  @ViewBuilder private var icon: some View {
    switch app {
    case .owlfolio:
      Image("AppIconPreview")
        .resizable()
        .scaledToFill()
        .clipShape(.rect(cornerRadius: corner, style: .continuous))
    case .tile:
      // A plain tile in exactly the widgets' navy, with the same faint light edge: the page's shape without its noise.
      RoundedRectangle(cornerRadius: corner, style: .continuous)
        .fill(Glance.background)
        .overlay {
          RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(.white.opacity(0.12), lineWidth: 1)
        }
    }
  }
}
