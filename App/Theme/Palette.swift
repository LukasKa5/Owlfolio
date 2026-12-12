import SwiftUI
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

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
  /// Secondary text that stays readable: at least 4.5:1 on the canvas, cards and navy.
  static let secondaryText = Color("SecondaryText")
  /// Amber for text and icons: darker on light surfaces, so it stays readable.
  static let amberText = Color("AmberText")
  static let canvas = DipwiseCanvas()
  static let card = Color("CardBackground")
  /// Text on a filled button: white on the deep green of light screens, ink on the mint of navy ones.
  #if canImport(UIKit)
  static let onTint = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark ? UIColor(Brand.owlInk) : .white
  })
  #else
  static let onTint = Color(nsColor: NSColor(name: nil) { appearance in
    appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(Brand.owlInk) : .white
  })
  #endif

  /// What comes through ETFs in "What You Really Own": the brand amber, the strongest contrast with the green of
  /// what's held directly, in both appearances.
  static let throughFunds = amber
}

extension TradeSide {
  var color: Color {
    switch self {
    case .buy: Palette.buy
    case .sell: Palette.sell
    case .watch: Palette.amber
    }
  }

  /// The same color for text on light surfaces: amber darkens so words stay readable.
  var textColor: Color {
    switch self {
    case .buy: Palette.buy
    case .sell: Palette.sell
    case .watch: Palette.amberText
    }
  }
}
