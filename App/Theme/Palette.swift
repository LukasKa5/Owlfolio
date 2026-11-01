import SwiftUI
import UIKit

/// Dipwise colors that adapt between light and dark appearance (from the asset catalog).
/// Fixed brand colors live in `Brand`.
enum Palette {
  /// Buy zones, gains, and primary actions.
  /// The named asset, not `.accentColor`, so it follows a navy card's dark environment: mint on navy, deep green on light.
  static let buy = Color("AccentColor")
  /// Sell zones and losses.
  static let sell = Color("SellColor")
  static let gain = buy
  static let loss = sell
  static let green = buy
  /// The owl's accent: highlights, streaks, and "almost there".
  static let amber = Color("BrandAmber")
  static let canvas = Color("CanvasBackground")
  static let card = Color("CardBackground")
  /// Text on a filled button: white on the deep green of light screens, ink on the mint of navy ones.
  static let onTint = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark ? UIColor(Brand.owlInk) : .white
  })
}

extension TradeSide {
  var color: Color {
    switch self {
    case .buy: Palette.buy
    case .sell: Palette.sell
    case .watch: Palette.amber
    }
  }
}
