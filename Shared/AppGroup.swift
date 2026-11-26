import Foundation

enum AppGroup {
  static let id = "group.app.kaniansky.owlfolio"

  static var defaults: UserDefaults {
    UserDefaults(suiteName: id) ?? .standard
  }
}
