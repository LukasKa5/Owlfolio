import Foundation
import Observation
import SwiftUI

/// Whether Dippy is awake, shared by every owl in the app.
/// Dippy falls asleep when the app is closed while the market is closed. Coming back, you find him asleep, and a few
/// seconds later he wakes up to say hello (or straight away if you tap him). Once he's awake he stays awake until the
/// app is closed.
@MainActor
@Observable
final class OwlWake {
  static let shared = OwlWake()

  private(set) var isAwake = MarketClock.isOpen()

  func wake() {
    guard !isAwake else { return }
    withAnimation(.smooth(duration: 0.5)) { isAwake = true }
  }

  private var wakeTask: Task<Void, Never>?
  /// Asks every owl on screen to wake up the cute way: one eye first. They call `wake()` when they're done.
  private(set) var wakeRequests = 0

  /// Call when the app comes to the foreground.
  func appDidBecomeActive() {
    wakeTask?.cancel()
    if MarketClock.isOpen() {
      isAwake = true
      return
    }
    guard !isAwake else { return }
    wakeTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(3))
      guard !Task.isCancelled else { return }
      self?.wakeRequests += 1
      // If no owl is on screen to play it, he's simply awake.
      try? await Task.sleep(for: .seconds(3))
      guard !Task.isCancelled else { return }
      self?.wake()
    }
  }

  /// Call when the app is closed. Dippy goes to sleep if the market is closed.
  func appDidEnterBackground() {
    wakeTask?.cancel()
    isAwake = MarketClock.isOpen()
  }
}
