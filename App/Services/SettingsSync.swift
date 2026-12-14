import Foundation

/// Settings, progress and streaks travel with the user's iCloud when they're signed in, the same as their stocks:
/// change the currency on the iPhone and the Mac has it too. Signed out, they stay on the device.
@MainActor
enum SettingsSync {
  /// What follows the user between devices. Device-only things (notification state, caches, the intro) stay put.
  static let keys: [String] = [
    AlertSettings.headsUpEnabledKey, AlertSettings.bigDaysKey, AlertSettings.headsUpThresholdKey, WeeklyReportNotice.enabledKey,
    AlertSettings.shareWithFlockKey, AlertSettings.baseCurrencyKey, AlertSettings.cashBalanceKey,
    AlertSettings.quietHoursKey, AlertSettings.briefReminderKey, AlertSettings.briefReminderMinutesKey,
    AlertSettings.investorStyleKey, AlertSettings.showsBriefKey, "appearanceMode", DippyOutfit.storageKey,
    ProgressStore.storageKey, ProgressStore.dailyKey, "flock.checkIn", "flock.checkInHistory", "flock.following", "menuBar.showsValue", DippyName.key,
  ]

  private static var store: NSUbiquitousKeyValueStore { .default }
  private static var observer: NSObjectProtocol?

  static var isOn: Bool { DataStore.shared.isSynced }

  /// Starts listening for changes from other devices, and brings this device up to date.
  static func start() {
    guard isOn else { return }
    if observer == nil {
      observer = NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                                                        object: store, queue: .main) { _ in
        MainActor.assumeIsolated { pull() }
      }
    }
    if defaultsObserver == nil {
      // Any change here goes up a moment later, gathered so a burst of changes is one upload.
      defaultsObserver = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { _ in
        MainActor.assumeIsolated {
          pending?.cancel()
          pending = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { push() }
          }
        }
      }
    }
    store.synchronize()
    pull()
  }

  private static var defaultsObserver: NSObjectProtocol?
  private static var pending: Task<Void, Never>?

  /// Sends this device's settings up, for example right after signing in.
  static func push() {
    guard isOn else { return }
    let defaults = UserDefaults.standard
    for key in keys {
      guard let value = defaults.object(forKey: key) as? NSObject else { continue }
      if (store.object(forKey: key) as? NSObject) != value { store.set(value, forKey: key) }
    }
    store.synchronize()
  }

  /// Takes what other devices saved. The streak keeps the best of both, so no device's progress is lost.
  static func pull() {
    guard isOn else { return }
    let defaults = UserDefaults.standard
    for key in keys {
      guard let value = store.object(forKey: key) as? NSObject else { continue }
      if (defaults.object(forKey: key) as? NSObject) != value { defaults.set(value, forKey: key) }
    }
    NotificationCenter.default.post(name: .settingsDidSync, object: nil)
  }

}

extension Notification.Name {
  static let settingsDidSync = Notification.Name("SettingsDidSync")
}
