import SwiftData
import SwiftUI

/// The person's own place in the app: who they are, what they've built, and their plan. Signed out, it's the same
/// screen with an invitation to sign in, since everything else works without an account.
struct ProfileView: View {
  @Query private var holdings: [Holding]
  @Environment(SubscriptionManager.self) private var subscription
  @Environment(ProgressStore.self) private var progress
  @Environment(\.dismiss) private var dismiss
  @State private var showsPaywall = false
  @State private var showsManage = false
  @State private var showsProgress = false
  @State private var showsSignOut = false
  @State private var showsDelete = false
  @AppStorage(DippyName.key) private var nickname = ""
  @AppStorage(AvatarColor.key) private var avatarColor = AvatarColor.mint.rawValue
  @State private var showsRedeem = false
  @State private var showsCreate = false
  @State private var isRestoring = false
  @State private var restoreMessage: LocalizedStringKey?
  @Environment(\.modelContext) private var modelContext
  @Environment(FlockService.self) private var flock
  @State private var deleteError: String?

  private var account: AccountStore.Account? { AccountStore.shared.account }
  private var activeAlerts: Int { holdings.reduce(0) { $0 + $1.activeAlerts.count } }

  var body: some View {
    ScrollView {
      VStack(spacing: 24) {
        hero
        stats
        planCard
        links
        if account != nil { accountActions }
        Text("Owlfolio works the same without an account.")
          .font(.footnote)
          .foregroundStyle(Palette.secondaryText)
          .multilineTextAlignment(.center)
          .padding(.horizontal, 12)
      }
      .padding(20)
      .frame(maxWidth: 600)
      .frame(maxWidth: .infinity)
      .dipwiseNoSideScroll()
    }
    .background(Palette.canvas)
    .navigationTitle("Profile")
    .navigationBarTitleDisplayMode(.inline)
    .dipwiseSheet(isPresented: $showsPaywall) { PaywallView() }
    .dipwiseSheet(isPresented: $showsProgress) { ProgressHubView() }
    .dipwiseManageSubscriptions(isPresented: $showsManage)
    .offerCodeRedemption(isPresented: $showsRedeem)
    .dipwiseSheet(isPresented: $showsCreate) { CreateAccountView() }
    .alert("Couldn't delete your account", isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })) {
      Button("OK", role: .cancel) {}
    } message: {
      Text(deleteError ?? "")
    }
    .confirmationDialog("Sign out of Owlfolio?", isPresented: $showsSignOut, titleVisibility: .visible) {
      Button("Sign Out", role: .destructive) { AccountStore.shared.signOut() }
    } message: {
      Text("Your stocks, plans and alerts stay on this device, but stop syncing with your other devices. Sign in again any time to bring everything back.")
    }
    .alert("Delete your account?", isPresented: $showsDelete) {
      Button("Cancel", role: .cancel) {}
      Button("Delete Account", role: .destructive, action: deleteAccount)
    } message: {
      Text("Your account and all your data are deleted from every device: stocks, plans, alerts, progress and what you shared with the Flock. This can't be undone. A subscription continues until you cancel it in Manage Subscription.")
    }
  }

  /// Deleting the account deletes everything, everywhere: stocks, plans and alerts on every device, what was shared
  /// with the Flock, settings and the account itself. A subscription stays with the Apple Account.
  private func deleteAccount() {
    Task {
      await UserData.deleteEverything(in: modelContext, flock: flock)
      DataStore.shared.resetToLocal()
    }
  }

  private func restore() {
    isRestoring = true
    restoreMessage = nil
    Task {
      await subscription.restore()
      isRestoring = false
      restoreMessage = subscription.isPro ? "Your purchases are restored." : "No purchases found for this Apple Account."
    }
  }

  // MARK: Hero

  private var hero: some View {
    VStack(spacing: 14) {
      ProfileAvatar(size: 96)
      if let account {
        VStack(spacing: 4) {
          if let name = DippyName.resolve(nickname) {
            Text(name)
              .font(.title2.bold())
          }
          if let email = account.email {
            Text(email)
              .font(.subheadline)
              .foregroundStyle(.white.opacity(0.8))
          }
        }
        nameField
        HStack(spacing: 8) {
          Label(account.provider == .apple ? "Signed in with Apple" : (account.provider == .google ? "Signed in with Google" : "Owlfolio account"),
                systemImage: account.provider == .apple ? "apple.logo" : "person.crop.circle.badge.checkmark")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white.opacity(0.8))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.white.opacity(0.1), in: .capsule)
          if subscription.isPro { ProBadge() }
        }
      } else {
        nameField
        VStack(spacing: 6) {
          Text("Use Owlfolio on all your devices")
            .font(.title2.bold())
            .multilineTextAlignment(.center)
          Text("Sign in to sync your stocks, alerts and progress to every device with your Apple Account. Without an account, everything stays on this device.")
            .font(.subheadline)
            .foregroundStyle(.white.opacity(0.8))
            .multilineTextAlignment(.center)
        }
        SignInButtons(isOnDark: true)
          .frame(maxWidth: 360)
        Button {
          showsCreate = true
        } label: {
          Text("Use Email Instead")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Brand.mint)
            .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
      }
    }
    .frame(maxWidth: .infinity)
    .padding(24)
    .heroCardStyle()
  }

  /// What Dippy calls you, typed right here, with or without an account. Signing in fills it with your first name if
  /// it's still empty.
  private var nameField: some View {
    VStack(spacing: 6) {
      Text("What should Dippy call you?")
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.white.opacity(0.85))
      TextField("Your name", text: $nickname)
        .font(.headline)
        .multilineTextAlignment(.center)
        #if os(iOS)
        .textContentType(.givenName)
        #endif
        .submitLabel(.done)
        .autocorrectionDisabled()
        .foregroundStyle(.white)
        .tint(Brand.mint)
        .padding(.horizontal, 16)
        .frame(minHeight: 44)
        .background(.white.opacity(0.12), in: .capsule)
        .overlay { Capsule().strokeBorder(.white.opacity(0.18)) }
        .frame(maxWidth: 300)
        .onAppear {
          if nickname.isEmpty, let first = DippyName.firstName(account?.name) { nickname = first }
        }
      colorPicker
        .padding(.top, 6)
    }
  }

  /// The picture's color, picked right under it.
  private var colorPicker: some View {
    HStack(spacing: 12) {
      ForEach(AvatarColor.allCases) { option in
        let isOn = avatarColor == option.rawValue
        Button {
          withAnimation(.snappy) { avatarColor = option.rawValue }
        } label: {
          Circle()
            .fill(option.gradient)
            .frame(width: 28, height: 28)
            .padding(4)
            .overlay { Circle().strokeBorder(.white, lineWidth: isOn ? 2.5 : 0) }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(option.title))
        .accessibilityAddTraits(isOn ? .isSelected : [])
      }
    }
    .sensoryFeedback(.selection, trigger: avatarColor)
  }

  // MARK: Stats

  private var stats: some View {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
      stat("\(progress.streak)", "Streak")
      stat("\(progress.longestStreak)", "Best")
      stat("\(holdings.count)", "Stocks")
      stat("\(activeAlerts)", "Alerts")
    }
  }

  private func stat(_ value: String, _ title: LocalizedStringKey) -> some View {
    VStack(spacing: 4) {
      Text(value)
        .font(.title3.bold().monospacedDigit())
        .lineLimit(1)
        .dipwiseScale(0.6)
      Text(title)
        .font(.caption)
        .foregroundStyle(Palette.secondaryText)
        .lineLimit(1)
        .dipwiseScale(0.7)
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, 14)
    .cardStyle(cornerRadius: 18)
    .accessibilityElement(children: .combine)
  }

  // MARK: Plan

  private var planCard: some View {
    VStack(spacing: 0) {
      Button {
        if subscription.isPro { showsManage = true } else { showsPaywall = true }
      } label: {
        row(subscription.isPro ? "Owlfolio Pro" : "Upgrade to Owlfolio Pro",
            detail: subscription.isPro ? "Manage your subscription" : "Unlimited alerts, your odds, and the full flock",
            systemImage: "crown.fill", tint: Palette.amber)
          .padding(16)
      }
      .buttonStyle(.plain)
      Divider().padding(.leading, 62)
      Button(action: restore) {
        row(isRestoring ? "Restoring…" : "Restore Purchases", detail: restoreMessage, systemImage: "arrow.clockwise", tint: Palette.buy)
          .padding(16)
      }
      .buttonStyle(.plain)
      .disabled(isRestoring)
      Divider().padding(.leading, 62)
      Button {
        showsRedeem = true
      } label: {
        row("Redeem Code", detail: nil, systemImage: "ticket.fill", tint: Palette.buy)
          .padding(16)
      }
      .buttonStyle(.plain)
    }
    .cardStyle()
  }

  // MARK: Links

  private var links: some View {
    VStack(spacing: 0) {
      Button {
        showsProgress = true
      } label: {
        row("Progress and Achievements", detail: progress.streak == 1 ? "1-day streak" : "\(progress.streak)-day streak",
            systemImage: "flame.fill", tint: Palette.amber)
          .padding(16)
      }
      .buttonStyle(.plain)
      Divider().padding(.leading, 62)
      NavigationLink {
        PrivacyPolicyView()
      } label: {
        row("Privacy Policy", detail: nil, systemImage: "hand.raised.fill", tint: Palette.buy)
          .padding(16)
      }
      .buttonStyle(.plain)
    }
    .cardStyle()
  }

  private func row(_ title: LocalizedStringKey, detail: LocalizedStringKey?, systemImage: String, tint: Color) -> some View {
    HStack(spacing: 14) {
      Image(systemName: systemImage)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(tint)
        .frame(width: 32, height: 32)
        .background(tint.opacity(0.14), in: .rect(cornerRadius: 9, style: .continuous))
      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .font(.body.weight(.medium))
          .foregroundStyle(.primary)
        if let detail {
          Text(detail)
            .font(.footnote)
            .foregroundStyle(Palette.secondaryText)
        }
      }
      Spacer(minLength: 8)
      Image(systemName: "chevron.forward")
        .font(.footnote.weight(.semibold))
        .foregroundStyle(Palette.secondaryText)
    }
    .contentShape(.rect)
  }

  // MARK: Account

  private var accountActions: some View {
    VStack(spacing: 0) {
      Button("Sign Out") { showsSignOut = true }
        .frame(maxWidth: .infinity, minHeight: 52)
      Divider()
      Button("Delete Account", role: .destructive) { showsDelete = true }
        .frame(maxWidth: .infinity, minHeight: 52)
    }
    .font(.body.weight(.medium))
    .cardStyle()
  }
}

/// Your picture: Dippy, in the outfit you've earned, on a circle in the color you picked, with your initial on a
/// small badge, the way a contact's photo carries a monogram. Before there's a name, just Dippy.
struct ProfileAvatar: View {
  var size: CGFloat
  @AppStorage(DippyName.key) private var nickname = ""
  @AppStorage(AvatarColor.key) private var colorName = AvatarColor.mint.rawValue

  var body: some View {
    let color = AvatarColor(rawValue: colorName) ?? .mint
    ZStack {
      Circle()
        .fill(color.gradient)
      OwlMark()
        .frame(width: size * 0.62, height: size * 0.7)
        .offset(y: size * 0.06)
    }
    .frame(width: size, height: size)
    .clipShape(.circle)
    .overlay {
      Circle().strokeBorder(.white.opacity(0.9), lineWidth: max(1.5, size * 0.03))
    }
    .overlay(alignment: .bottomTrailing) {
      if let initial = DippyName.resolve(nickname)?.first {
        Text(String(initial).uppercased())
          .font(.system(size: size * 0.2, weight: .heavy, design: .rounded))
          .foregroundStyle(.white)
          .frame(width: size * 0.34, height: size * 0.34)
          .background(color.badge, in: .circle)
          .overlay { Circle().strokeBorder(.white, lineWidth: max(1.5, size * 0.03)) }
          .offset(x: size * 0.02, y: size * 0.02)
          .transition(.scale.combined(with: .opacity))
      }
    }
    .animation(.bouncy, value: nickname.isEmpty)
    .accessibilityHidden(true)
  }
}

/// The colors people can give their picture, each a soft gradient with a deeper shade for the initial's badge.
enum AvatarColor: String, CaseIterable, Identifiable {
  case mint, sky, sunset, violet, coral, night

  static let key = "profile.avatarColor"
  var id: Self { self }

  private var colors: (Color, Color) {
    switch self {
    case .mint: (Color(red: 0.36, green: 0.86, blue: 0.66), Color(red: 0.05, green: 0.55, blue: 0.42))
    case .sky: (Color(red: 0.45, green: 0.75, blue: 1.0), Color(red: 0.13, green: 0.42, blue: 0.85))
    case .sunset: (Color(red: 1.0, green: 0.78, blue: 0.36), Color(red: 0.93, green: 0.5, blue: 0.13))
    case .violet: (Color(red: 0.72, green: 0.6, blue: 1.0), Color(red: 0.42, green: 0.27, blue: 0.86))
    case .coral: (Color(red: 1.0, green: 0.6, blue: 0.58), Color(red: 0.88, green: 0.3, blue: 0.35))
    case .night: (Color(red: 0.25, green: 0.36, blue: 0.55), Color(red: 0.06, green: 0.12, blue: 0.24))
    }
  }

  var gradient: LinearGradient { LinearGradient(colors: [colors.0, colors.1], startPoint: .top, endPoint: .bottom) }
  var badge: Color { colors.1 }

  var title: LocalizedStringKey {
    switch self {
    case .mint: "Mint"
    case .sky: "Sky"
    case .sunset: "Sunset"
    case .violet: "Violet"
    case .coral: "Coral"
    case .night: "Night"
    }
  }
}
