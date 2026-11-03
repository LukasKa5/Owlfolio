import SwiftUI

/// Fixed "night watch" brand colors shared by the app, widgets, and watch.
enum Brand {
  static let nightTop = Color(red: 0.086, green: 0.251, blue: 0.353)
  static let nightMiddle = Color(red: 0.047, green: 0.141, blue: 0.220)
  /// The navy widgets and Live Activities sit on: the same blue the Mac menu bar panel shows.
  static let widgetNavy = Color(red: 0.071, green: 0.141, blue: 0.216)
  static let nightBottom = Color(red: 0.024, green: 0.059, blue: 0.110)
  static let mint = Color(red: 0.184, green: 0.902, blue: 0.627)
  static let amber = Color(red: 1.0, green: 0.698, blue: 0.141)
  static let loss = Color(red: 1.0, green: 0.361, blue: 0.388)
  /// Buy and sell on navy, for widgets, Apple Watch, and Live Activities. They match the app's Palette on navy exactly.
  static let buy = mint
  static let sell = Color(red: 1.0, green: 0.361, blue: 0.388)
  static let owlWhite = Color(red: 0.933, green: 0.953, blue: 0.973)
  static let owlWing = Color(red: 0.776, green: 0.827, blue: 0.882)
  static let owlFeather = Color(red: 0.686, green: 0.753, blue: 0.824)
  static let owlInk = Color(red: 0.039, green: 0.106, blue: 0.180)
  /// Dippy's rosy cheeks when he blushes.
  static let owlBlush = Color(red: 1, green: 0.55, blue: 0.62)

}

extension TradeSide {
  /// Fixed buy/sell color for surfaces without the app's asset catalog.
  var brandColor: Color {
    switch self {
    case .buy: Glance.buy
    case .sell: Glance.sell
    case .watch: Brand.amber
    }
  }
}

/// Colors for widgets, Live Activities and complications: the app's own canvas, cards, green and red, in light and
/// dark, so a widget looks like a piece of the app on the Home Screen.
enum Glance {
  static let background = dynamic(light: 0xEDF1F6, dark: 0x04090F)
  static let tile = dynamic(light: 0xFFFFFF, dark: 0x13273B)
  static let text = dynamic(light: 0x0A1B2E, dark: 0xFFFFFF)
  static let secondary = dynamic(light: 0x4F5B68, dark: 0xBCC8D4)
  static let track = dynamic(light: 0xD9DFE6, dark: 0x2A3B4D)
  static let buy = dynamic(light: 0x067D55, dark: 0x2FE6A0)
  static let sell = dynamic(light: 0xC92A35, dark: 0xFF5C63)

  private static func dynamic(light: UInt32, dark: UInt32) -> Color {
    #if os(watchOS)
    // The watch is always dark.
    Color(uiColor: UIColor(hex: dark))
    #elseif canImport(UIKit)
    Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    #else
    Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(hex: dark) : NSColor(hex: light) })
    #endif
  }
}

#if canImport(UIKit)
private extension UIColor {
  convenience init(hex: UInt32) {
    self.init(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
  }
}
#else
private extension NSColor {
  convenience init(hex: UInt32) {
    self.init(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
  }
}
#endif
