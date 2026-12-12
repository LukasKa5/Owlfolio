import Foundation
import Observation
import StoreKit
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Tracks Owlfolio Pro entitlement through StoreKit 2.
@MainActor
@Observable
final class SubscriptionManager {
  static let monthlyID = "dipwise.pro.monthly"
  static let yearlyID = "dipwise.pro.yearly"
  static let lifetimeID = "dipwise.pro.lifetime"
  static let productIDs = [yearlyID, monthlyID, lifetimeID]
  /// What the paywall sells. Lifetime stays unlocked for anyone who has it, but isn't offered: Dipwise pays for market
  /// data every month, and yearly members are what keep it running.
  static let offeredIDs = [yearlyID, monthlyID]

  private(set) var hasActiveSubscription = AlertSettings.isPro
  /// The plan the user already has, so the paywall never sells them a second one.
  private(set) var activeProductID: String?
  /// Whether this Apple Account can still start the yearly plan's free week, so buttons only offer it when it's real.
  private(set) var isTrialEligible = true
  /// The yearly plan's price in the App Store's own words, like "€49.99", so every button that offers the trial can say
  /// what follows it.
  private(set) var yearlyPrice: String?
  #if DEBUG
  /// Lets you try Pro features in the simulator, where sandbox purchases can't complete.
  var previewPro = UserDefaults.standard.bool(forKey: "previewPro") {
    didSet {
      UserDefaults.standard.set(previewPro, forKey: "previewPro")
      cacheProState()
    }
  }
  #endif

  private var updatesTask: Task<Void, Never>?
  /// Counts checks of the Apple Account's purchases. Several can run at once (coming back to the app, a purchase, a
  /// renewal arriving); only the newest one's answer counts, so an older check that started before a purchase can
  /// never switch Pro back off after it.
  private var refreshCount = 0

  var isPro: Bool {
    #if DEBUG
    hasActiveSubscription || previewPro
    #else
    hasActiveSubscription
    #endif
  }

  func start() {
    guard updatesTask == nil else { return }
    NotificationCenter.default.addObserver(forName: .accountDidSignIn, object: nil, queue: .main) { [weak self] _ in
      Task { @MainActor in await self?.restoreQuietly() }
    }
    // Back in the app: check again, so a renewal, a refund, an expiry or a purchase on another device of the same
    // Apple Account shows at once instead of on the next launch.
    #if canImport(UIKit)
    let becameActive = UIApplication.didBecomeActiveNotification
    #else
    let becameActive = NSApplication.didBecomeActiveNotification
    #endif
    NotificationCenter.default.addObserver(forName: becameActive, object: nil, queue: .main) { [weak self] _ in
      Task { @MainActor in await self?.refreshEntitlements() }
    }
    updatesTask = Task { [weak self] in
      for await update in Transaction.updates {
        // Purchases made elsewhere, renewals, Ask to Buy approvals and refunds all arrive here.
        if case .verified(let transaction) = update {
          await transaction.finish()
          if transaction.revocationDate == nil, transaction.expirationDate.map({ $0 > .now }) ?? true {
            self?.grant(transaction)
            continue
          }
        }
        await self?.refreshEntitlements()
      }
    }
    Task { await refreshEntitlements() }
  }

  /// A purchase that just went through: Pro at once, from the transaction itself, without waiting for the App Store
  /// to list it among the account's purchases, which can lag a moment, especially in the sandbox.
  func grant(_ transaction: Transaction) {
    guard Self.productIDs.contains(transaction.productID), transaction.revocationDate == nil else { return }
    refreshCount += 1
    if activeProductID != Self.lifetimeID { activeProductID = transaction.productID }
    hasActiveSubscription = true
    cacheProState()
  }

  func refreshEntitlements() async {
    refreshCount += 1
    let check = refreshCount
    var active: String?
    for await result in Transaction.currentEntitlements {
      if case .verified(let transaction) = result,
         Self.productIDs.contains(transaction.productID),
         transaction.revocationDate == nil {
        // Lifetime wins over a subscription bought before it.
        if active != Self.lifetimeID { active = transaction.productID }
      }
    }
    // A newer check, or a purchase, has answered since this one started.
    guard check == refreshCount else { return }
    activeProductID = active
    hasActiveSubscription = active != nil
    cacheProState()
    if let yearly = try? await Product.products(for: [Self.yearlyID]).first, let info = yearly.subscription {
      yearlyPrice = yearly.displayPrice
      let hasTrial = info.introductoryOffer?.paymentMode == .freeTrial
      isTrialEligible = hasTrial ? await info.isEligibleForIntroOffer : false
    }
  }

  /// Checks the Apple Account's purchases again without asking anything, for example right after signing in.
  func restoreQuietly() async {
    await refreshEntitlements()
  }

  func restore() async {
    try? await AppStore.sync()
    await refreshEntitlements()
  }

  private func cacheProState() {
    UserDefaults.standard.set(isPro, forKey: AlertSettings.isProKey)
    // Widgets read it from the App Group, to show or lock Pro widgets.
    AppGroup.defaults.set(isPro, forKey: "isPro")
    MarketData.isRealTime = isPro
  }
}
