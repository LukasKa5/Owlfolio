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
#endif
