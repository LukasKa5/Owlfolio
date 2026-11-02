import Foundation
import SwiftData

/// When to ask for a rating: after Dippy has done his job at least once, never during setup or near a paywall.
enum ReviewMoment {
  private static let askedKey = "review.askedAfterAlert"

  @MainActor
  static func isDue(in context: ModelContext) -> Bool {
    guard !UserDefaults.standard.bool(forKey: askedKey) else { return false }
    let fired = (try? context.fetchCount(FetchDescriptor<PriceAlert>(predicate: #Predicate { $0.triggeredAt != nil }))) ?? 0
    guard fired > 0 else { return false }
    UserDefaults.standard.set(true, forKey: askedKey)
    return true
  }
}
