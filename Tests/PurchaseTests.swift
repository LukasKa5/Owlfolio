import StoreKit
import StoreKitTest
import Testing
@testable import Dipwise

/// The whole purchase path, on Apple's local StoreKit test engine: no account, no real money.
@Suite("Purchases", .serialized)
@MainActor
struct PurchaseTests {
  /// A clean store for each test. Clearing takes a moment to reach StoreKit, so wait until nothing is left.
  private func session() async throws -> SKTestSession {
    let session = try SKTestSession(configurationFileNamed: "Dipwise")
    session.disableDialogs = true
    session.clearTransactions()
    for _ in 0..<50 {
      var isClear = true
      for await _ in Transaction.currentEntitlements { isClear = false }
      if isClear { break }
      try await Task.sleep(for: .milliseconds(100))
    }
    return session
  }

  /// Expiry and refunds take a moment to reach StoreKit, just as they do for a real customer.
  private func locks(_ manager: SubscriptionManager) async -> Bool {
    for _ in 0..<80 {
      await manager.refreshEntitlements()
      if !manager.hasActiveSubscription { return true }
      try? await Task.sleep(for: .milliseconds(100))
    }
    return false
  }

  private func product(_ id: String) async throws -> Product {
    let products = try await Product.products(for: [id])
    return try #require(products.first)
  }

  @Test("All three plans load")
  func productsLoad() async throws {
    let keep = try await session()
    let products = try await Product.products(for: SubscriptionManager.productIDs)
    #expect(Set(products.map(\.id)) == Set(SubscriptionManager.productIDs))
    _ = keep
  }

  @Test("Yearly has a 7-day free trial; monthly has none")
  func trial() async throws {
    let keep = try await session()
    let yearly = try await product(SubscriptionManager.yearlyID)
    let offer = try #require(yearly.subscription?.introductoryOffer)
    #expect(offer.paymentMode == .freeTrial)
    #expect(offer.period.unit == .week)
    let monthly = try await product(SubscriptionManager.monthlyID)
    #expect(monthly.subscription?.introductoryOffer == nil)
    _ = keep
  }

  @Test("Buying a subscription unlocks Pro, and it locks again when it expires")
  func subscribeAndExpire() async throws {
    let session = try await session()
    let manager = SubscriptionManager()
    await manager.refreshEntitlements()
    #expect(!manager.hasActiveSubscription)

    let result = try await product(SubscriptionManager.monthlyID).purchase()
    guard case .success(.verified(let transaction)) = result else {
      Issue.record("The purchase didn't complete: \(result)")
      return
    }
    await transaction.finish()
    await manager.refreshEntitlements()
    #expect(manager.hasActiveSubscription)

    // The customer cancels, so it doesn't renew, and then the paid period runs out.
    try session.disableAutoRenewForTransaction(identifier: UInt(transaction.id))
    try session.expireSubscription(productIdentifier: SubscriptionManager.monthlyID)
    #expect(await locks(manager))
  }

  @Test("Lifetime stays unlocked")
  func lifetime() async throws {
    let keep = try await session()
    let manager = SubscriptionManager()
    let result = try await product(SubscriptionManager.lifetimeID).purchase()
    guard case .success(.verified(let transaction)) = result else {
      Issue.record("The purchase didn't complete: \(result)")
      return
    }
    await transaction.finish()
    await manager.refreshEntitlements()
    #expect(manager.hasActiveSubscription)
    _ = keep
  }

  @Test("A refund takes Pro away")
  func refund() async throws {
    let session = try await session()
    let manager = SubscriptionManager()
    let result = try await product(SubscriptionManager.lifetimeID).purchase()
    guard case .success(.verified(let transaction)) = result else {
      Issue.record("The purchase didn't complete: \(result)")
      return
    }
    await transaction.finish()
    try session.refundTransaction(identifier: UInt(transaction.id))
    #expect(await locks(manager))
  }
}
