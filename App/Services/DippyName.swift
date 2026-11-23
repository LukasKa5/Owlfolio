import Foundation

/// What Dippy calls the person: the name they typed, which works without an account, or, once they sign in and
/// haven't typed one, the first name from their account. Shown on the profile, Dippy's sign, and Home's greeting.
enum DippyName {
  static let key = "dippyNickname"

  /// The name to use, or nil when there's none yet.
  @MainActor
  static var current: String? { resolve(UserDefaults.standard.string(forKey: key)) }

  /// The typed nickname when there is one, otherwise the account's first name.
  @MainActor
  static func resolve(_ nickname: String?) -> String? {
    let typed = nickname?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    if !typed.isEmpty { return typed }
    return firstName(AccountStore.shared.account?.name)
  }

  /// Signing in fills the name in for people who never typed one, so Dippy greets them by name straight away.
  static func adopt(accountName: String?) {
    let typed = UserDefaults.standard.string(forKey: key)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    guard typed.isEmpty, let first = firstName(accountName) else { return }
    UserDefaults.standard.set(first, forKey: key)
  }

  static func firstName(_ name: String?) -> String? {
    guard let first = name?.split(separator: " ").first.map(String.init), !first.isEmpty else { return nil }
    return first
  }
}
