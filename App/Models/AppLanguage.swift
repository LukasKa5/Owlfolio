import Foundation

/// The app's own language choice, independent of the device's.
enum AppLanguage {
  static let key = "appLanguage"
  static let all: [(code: String, name: String)] = [
    ("en", "English"), ("de", "Deutsch"), ("es", "Español"), ("fr", "Français"), ("it", "Italiano"),
    ("pt-BR", "Português (Brasil)"), ("ja", "日本語"), ("ko", "한국어"),
  ]

  /// Takes effect on the next launch, when the system reads this key. An empty code follows the device again.
  static func apply(_ code: String) {
    if code.isEmpty {
      UserDefaults.standard.removeObject(forKey: "AppleLanguages")
    } else {
      UserDefaults.standard.set([code], forKey: "AppleLanguages")
    }
  }
}
