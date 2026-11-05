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

/// Colors for widgets, Live Activities and complications, always on the app icon's navy.
enum Glance {
  /// Widgets, Live Activities and complications are always the app icon's night: the same navy, top to bottom.
  static let background = LinearGradient(colors: [Brand.nightTop, Brand.nightBottom], startPoint: .top, endPoint: .bottom)
  static let tile = Color.white.opacity(0.08)
  static let text = Color.white
  static let secondary = Color(red: 0.737, green: 0.784, blue: 0.831)
  static let track = Color.white.opacity(0.16)
  static let buy = Brand.mint
  static let sell = Color(red: 1.0, green: 0.361, blue: 0.388)
  /// The flat navy for places that can't take a gradient, like the Live Activity's tint.
  static let navy = Brand.nightMiddle
}


