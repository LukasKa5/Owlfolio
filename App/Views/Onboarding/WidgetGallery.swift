#if DEBUG
import SwiftUI
import WidgetKit

/// Development only: every Home Screen and desktop widget in every size it offers, at the Mac's sizes, filled from the
/// intro's sample data, for checking layouts. Launch with `-marketingScene widget-gallery`, and add `-galleryPage 1`
/// for the extra large sizes.
struct WidgetGallery: View {
  var model: OnboardingModel

  private static let small = CGSize(width: 170, height: 170)
  private static let medium = CGSize(width: 364, height: 170)
  private static let large = CGSize(width: 364, height: 382)
  private static let extraLarge = CGSize(width: 752, height: 382)
  private static let extraLargePortrait = CGSize(width: 364, height: 752)

  private var page: Int {
    let arguments = ProcessInfo.processInfo.arguments
    guard let index = arguments.firstIndex(of: "-galleryPage"), arguments.indices.contains(index + 1) else { return 0 }
    return Int(arguments[index + 1]) ?? 0
  }

  private var portfolioEntry: PortfolioEntry {
    PortfolioEntry(date: .now, portfolio: model.samplePortfolio, closest: model.sampleStatuses.first,
                   movers: model.previewSymbols.compactMap { model.quotes[$0] }.sorted { abs($0.change) > abs($1.change) })
  }

  private var plansEntry: PlansEntry { PlansEntry(date: .now, statuses: model.sampleStatuses) }

  var body: some View {
    ScrollView {
      VStack(spacing: 18) {
        switch page {
        case 1:
          tile(Self.extraLarge, scale: 0.5) { PortfolioWidgetView(entry: portfolioEntry, previewFamily: .systemExtraLarge) }
          tile(Self.extraLarge, scale: 0.5) { PlansWidgetView(entry: plansEntry, previewFamily: .systemExtraLarge) }
          if #available(iOS 27.0, macOS 27.0, *) {
            HStack(spacing: 10) {
              tile(Self.extraLargePortrait, scale: 0.5) { PortfolioWidgetView(entry: portfolioEntry, previewFamily: .systemExtraLargePortrait) }
              tile(Self.extraLargePortrait, scale: 0.5) { PlansWidgetView(entry: plansEntry, previewFamily: .systemExtraLargePortrait) }
            }
          }
        case 2:
          tile(Self.large, scale: 0.9) { PortfolioWidgetView(entry: portfolioEntry, previewFamily: .systemLarge) }
          tile(Self.large, scale: 0.9) { PlansWidgetView(entry: plansEntry, previewFamily: .systemLarge) }
        default:
          HStack(spacing: 12) {
            tile(Self.small, scale: 0.9) { PortfolioWidgetView(entry: portfolioEntry, previewFamily: .systemSmall) }
            tile(Self.small, scale: 0.9) { PlansWidgetView(entry: plansEntry, previewFamily: .systemSmall) }
          }
          tile(Self.medium, scale: 0.9) { PortfolioWidgetView(entry: portfolioEntry, previewFamily: .systemMedium) }
          tile(Self.medium, scale: 0.9) { PlansWidgetView(entry: plansEntry, previewFamily: .systemMedium) }
          tile(Self.medium, scale: 0.9) {
            StockPlanWidgetView(entry: StockPlanEntry(date: .now, symbol: "NVDA", quote: model.quotes["NVDA"],
                                                      targets: model.sampleStatuses.map(\.target).filter { $0.symbol == "NVDA" }),
                                previewFamily: .systemMedium)
          }
        }
      }
      .padding(.vertical, 60)
      .frame(maxWidth: .infinity)
    }
    .background(DeviceFinish.wallpaper)
  }

  /// A widget at its real size, drawn smaller when needed so the widest ones fit on a phone screen.
  private func tile<Content: View>(_ size: CGSize, scale: CGFloat, @ViewBuilder content: () -> Content) -> some View {
    content()
      .padding(16)
      .frame(width: size.width, height: size.height)
      .background(Brand.nightMiddle, in: .rect(cornerRadius: 24, style: .continuous))
      .clipShape(.rect(cornerRadius: 24, style: .continuous))
      .overlay { RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.5), lineWidth: 1) }
      .scaleEffect(scale)
      .frame(width: size.width * scale, height: size.height * scale)
  }
}
#endif
