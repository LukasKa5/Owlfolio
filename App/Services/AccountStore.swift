import AuthenticationServices
import CryptoKit
import Foundation
import Observation
import Security

/// The optional account. Dipwise works fully without one. Whoever signs in is remembered in the Keychain on this
/// iPhone. Apple and Google accounts stay on the device; a Dipwise account also lives on the Dipwise server.
@MainActor
@Observable
final class AccountStore {
  static let shared = AccountStore()

  enum Provider: String, Codable {
    case apple, google, dipwise
  }

  struct Account: Codable, Equatable {
    var provider: Provider
    var userID: String
    var name: String?
    var email: String?
    /// The session for a Dipwise account.
    var token: String?

    /// The same ID on every device for this account, given to the App Store with a purchase, so the server can tie
    /// Pro to the account as well as to the Apple Account.
    var purchaseToken: UUID {
      var bytes = Array(SHA256.hash(data: Data("\(provider)-\(userID)".utf8)).prefix(16))
      bytes[6] = (bytes[6] & 0x0F) | 0x50
      bytes[8] = (bytes[8] & 0x3F) | 0x80
      return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                         bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }
  }

  private(set) var account: Account? = {
    #if DEBUG
    if ProcessInfo.processInfo.arguments.contains("-demoAccount") {
      return Account(provider: .apple, userID: "demo", name: "Alex Morgan", email: "alex@privaterelay.appleid.com")
    }
    #endif
    return AccountStore.load()
  }()

  func signIn(_ account: Account) {
    let wasSignedOut = self.account == nil
    self.account = account
    DippyName.adopt(accountName: account.name)
    if wasSignedOut { Self.didSignIn() }
    guard let data = try? JSONEncoder().encode(account) else { return }
    SecItemDelete(Self.query as CFDictionary)
    var item = Self.query
    item[kSecValueData as String] = data
    item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    SecItemAdd(item as CFDictionary, nil)
  }

  /// The name shown on the profile, which the person can change.
  func rename(to name: String) {
    guard var account else { return }
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    account.name = trimmed.isEmpty ? nil : trimmed
    signIn(account)
  }

  /// Signing out of Owlfolio leaves the stocks where they are: they sync through the user's iCloud, which belongs to
  /// their Apple Account, not to this account.
  func signOut() {
    account = nil
    SecItemDelete(Self.query as CFDictionary)
  }

  /// Signing in starts syncing: this device's stocks and settings join the user's iCloud, everything from their
  /// other devices arrives, and Pro is checked again, so a subscription bought before signing in carries over.
  private static func didSignIn() {
    Task { @MainActor in
      DataStore.shared.startSyncing()
      SettingsSync.push()
      SettingsSync.start()
      NotificationCenter.default.post(name: .accountDidSignIn, object: nil)
    }
  }

  /// Sign in with Apple only gives the name and email the first time, so keep what's already known after that.
  func signIn(with credential: ASAuthorizationAppleIDCredential) {
    let formatted = credential.fullName.map { PersonNameComponentsFormatter().string(from: $0) } ?? ""
    let known = account?.userID == credential.user ? account : nil
    signIn(Account(provider: .apple, userID: credential.user,
                   name: formatted.isEmpty ? known?.name : formatted, email: credential.email ?? known?.email))
  }

  private static let query: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "dipwise.account",
    kSecAttrAccount as String: "current",
  ]

  private static func load() -> Account? {
    var item = query
    item[kSecReturnData as String] = true
    var result: AnyObject?
    guard SecItemCopyMatching(item as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
    return try? JSONDecoder().decode(Account.self, from: data)
  }
}

/// Dipwise's own email and password accounts, on the quote server.
enum DipwiseAccounts {
  enum Action: String { case signUp = "signup", logIn = "login" }

  enum Failure: LocalizedError {
    case unavailable, emailTaken, wrongCredentials, weakPassword, invalidEmail, tooManyAttempts, other

    var errorDescription: String? {
      switch self {
      case .unavailable: String(localized: "Owlfolio accounts aren't available yet. You can sign in with Apple instead.")
      case .emailTaken: String(localized: "There's already an account with this email. Try signing in.")
      case .wrongCredentials: String(localized: "That email and password don't match.")
      case .weakPassword: String(localized: "Use at least 8 characters.")
      case .invalidEmail: String(localized: "That doesn't look like an email address.")
      case .tooManyAttempts: String(localized: "Too many tries. Please wait 15 minutes.")
      case .other: String(localized: "Something went wrong. Please try again.")
      }
    }
  }

  static func send(_ action: Action, email: String, password: String, name: String?) async throws -> AccountStore.Account {
    guard let base = MarketData.proxyURL else { throw Failure.unavailable }
    var request = URLRequest(url: base.appending(path: "accounts/\(action.rawValue)"))
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try JSONSerialization.data(withJSONObject: ["email": email, "password": password, "name": name as Any])
    let (data, _) = try await URLSession.shared.data(for: request)
    struct Reply: Decodable { var token: String?; var id: String?; var email: String?; var name: String?; var error: String? }
    let reply = try JSONDecoder().decode(Reply.self, from: data)
    if let token = reply.token, let id = reply.id {
      return AccountStore.Account(provider: .dipwise, userID: id, name: reply.name, email: reply.email, token: token)
    }
    switch reply.error {
    case "email_taken": throw Failure.emailTaken
    case "wrong_credentials": throw Failure.wrongCredentials
    case "weak_password": throw Failure.weakPassword
    case "invalid_email": throw Failure.invalidEmail
    case "too_many_attempts": throw Failure.tooManyAttempts
    default: throw Failure.other
    }
  }

  /// Deletes the account on the server.
  static func delete(token: String) async throws {
    guard let base = MarketData.proxyURL else { throw Failure.unavailable }
    var request = URLRequest(url: base.appending(path: "accounts"))
    request.httpMethod = "DELETE"
    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    let (_, response) = try await URLSession.shared.data(for: request)
    guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Failure.other }
  }
}

/// Sign in with Google through Google's own web page, with no SDK: OAuth 2 for native apps, with PKCE.
enum GoogleAuth {
  /// The iOS OAuth client ID from Google Cloud Console, like "1234-abc.apps.googleusercontent.com". While it's nil,
  /// App Store builds hide the Google button.
  static let clientID: String? = nil

  static var isConfigured: Bool { clientID != nil }

  enum Failure: LocalizedError {
    case notConfigured, noCode, noIdentity

    var errorDescription: String? {
      switch self {
      case .notConfigured: String(localized: "Sign in with Google isn't set up yet.")
      case .noCode, .noIdentity: String(localized: "Google didn't confirm who you are. Please try again.")
      }
    }
  }

  @MainActor
  static func signIn(anchor: ASPresentationAnchor) async throws -> AccountStore.Account {
    guard let clientID else { throw Failure.notConfigured }
    let scheme = clientID.components(separatedBy: ".").reversed().joined(separator: ".")
    let redirect = "\(scheme):/oauth2redirect"
    let verifier = randomString()
    let challenge = base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
    let state = randomString()

    var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
    components.queryItems = [
      URLQueryItem(name: "client_id", value: clientID),
      URLQueryItem(name: "redirect_uri", value: redirect),
      URLQueryItem(name: "response_type", value: "code"),
      URLQueryItem(name: "scope", value: "openid email profile"),
      URLQueryItem(name: "code_challenge", value: challenge),
      URLQueryItem(name: "code_challenge_method", value: "S256"),
      URLQueryItem(name: "state", value: state),
    ]
    let provider = AnchorProvider(anchor: anchor)
    let callback: URL = try await withCheckedThrowingContinuation { continuation in
      let session = ASWebAuthenticationSession(url: components.url!, callback: .customScheme(scheme)) { url, error in
        if let url { continuation.resume(returning: url) } else { continuation.resume(throwing: error ?? Failure.noCode) }
      }
      session.presentationContextProvider = provider
      session.start()
    }
    let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
    guard items.first(where: { $0.name == "state" })?.value == state,
          let code = items.first(where: { $0.name == "code" })?.value else { throw Failure.noCode }

    var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
    request.httpMethod = "POST"
    request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
    var form = URLComponents()
    form.queryItems = [
      URLQueryItem(name: "client_id", value: clientID),
      URLQueryItem(name: "code", value: code),
      URLQueryItem(name: "code_verifier", value: verifier),
      URLQueryItem(name: "grant_type", value: "authorization_code"),
      URLQueryItem(name: "redirect_uri", value: redirect),
    ]
    request.httpBody = form.percentEncodedQuery?.data(using: .utf8)
    let (data, _) = try await URLSession.shared.data(for: request)
    struct TokenResponse: Decodable { var id_token: String? }
    guard let token = try JSONDecoder().decode(TokenResponse.self, from: data).id_token else { throw Failure.noIdentity }
    return try account(fromIDToken: token)
  }

  /// Reads who signed in from the ID token, which came straight from Google over HTTPS.
  static func account(fromIDToken token: String) throws -> AccountStore.Account {
    let parts = token.components(separatedBy: ".")
    guard parts.count == 3 else { throw Failure.noIdentity }
    var payload = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
    payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
    struct Claims: Decodable { var sub: String; var name: String?; var email: String? }
    guard let data = Data(base64Encoded: payload), let claims = try? JSONDecoder().decode(Claims.self, from: data) else { throw Failure.noIdentity }
    return AccountStore.Account(provider: .google, userID: claims.sub, name: claims.name, email: claims.email)
  }

  private static func randomString() -> String {
    var bytes = [UInt8](repeating: 0, count: 32)
    _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
    return base64URL(Data(bytes))
  }

  private static func base64URL(_ data: Data) -> String {
    data.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
  }

  private final class AnchorProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
    let anchor: ASPresentationAnchor
    init(anchor: ASPresentationAnchor) { self.anchor = anchor }
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor { anchor }
  }
}

extension AccountStore.Account {
  /// The name to show: the person's own, or the start of their email, or a plain fallback.
  var displayName: String {
    if let name, !name.isEmpty { return name }
    if let email, let start = email.split(separator: "@").first { return String(start) }
    return String(localized: "Owlfolio Investor")
  }

  var initials: String {
    guard let name, !name.isEmpty else { return "" }
    return name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
  }
}

extension Notification.Name {
  static let accountDidSignIn = Notification.Name("AccountDidSignIn")
}
