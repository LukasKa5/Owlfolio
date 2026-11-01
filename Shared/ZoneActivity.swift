#if os(iOS)
import ActivityKit
import Foundation

/// A Live Activity following one stock on its way to the user's zone.
struct ZoneActivityAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    var price: String
    var change: Double
    /// Fraction of the way to the zone, 0 to 1.
    var progress: Double
    /// How far away it is, as a fraction. Zero once it's in the zone.
    var distance: Double
  }

  var symbol: String
  var zone: String
  var isBuy: Bool
}

/// A Live Activity following the whole portfolio through the trading day.
struct PortfolioActivityAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    var value: String
    var dayAmount: String
    var dayChange: Double
    /// The position moving most today, like "NVDA +2.1%".
    var mover: String?
    var updatedAt: Date
  }
}
#endif
