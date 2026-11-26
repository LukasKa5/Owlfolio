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
      NameGreeting()
      if let account {
        if let email = account.email {
          Text(email)
            .font(.subheadline)
            .foregroundStyle(.white.opacity(0.8))
        }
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
      DisclosureChevron()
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

/// Your picture: Dippy in the outfit you've earned, on the app's mint, with the name he calls you in a green bubble
/// across the bottom, like a name tag. Before there's a name, just Dippy.
struct ProfileAvatar: View {
  var size: CGFloat

  var body: some View {
    // Just Dippy, in the outfit the person earned. Their name is the headline beside or under him, not a tag on him.
    OwlMark()
      .frame(width: size * 0.8, height: size * 0.92)
      .frame(width: size, height: size)
      .accessibilityHidden(true)
  }
}

/// The person's name as the profile's headline, the way the intro says "Hi, I'm Dippy.": "Hi, Lukas" with the name in
/// mint. Tapping it edits it right there, in the same type, with nothing boxed around it; with no name yet, it asks.
struct NameGreeting: View {
  @AppStorage(DippyName.key) private var nickname = ""
  @State private var isEditing = false
  @FocusState private var isFocused: Bool

  private var name: String? { DippyName.resolve(nickname) }

  var body: some View {
    Group {
      if isEditing {
        VStack(spacing: 6) {
          TextField("Your name", text: $nickname)
            .font(.title.bold())
            .multilineTextAlignment(.center)
            #if os(iOS)
            .textContentType(.givenName)
            .textInputAutocapitalization(.words)
            #endif
            .autocorrectionDisabled()
            .submitLabel(.done)
            .foregroundStyle(Brand.mint)
            .tint(Brand.mint)
            .focused($isFocused)
            .onSubmit { finish() }
          // A thin mint line instead of a box, like writing on the card itself.
          Capsule()
            .fill(Brand.mint.opacity(0.7))
            .frame(width: 180, height: 2)
          Text("Dippy uses it to greet you. It stays on your devices.")
            .font(.caption)
            .foregroundStyle(.white.opacity(0.7))
        }
        .frame(maxWidth: 320)
        .onAppear { isFocused = true }
        .onChange(of: isFocused) { _, focused in if !focused { finish() } }
      } else if let name {
        VStack(spacing: 8) {
          Text("Hi, \(Text(name).foregroundStyle(Brand.mint))")
            .font(.title.bold())
            .lineLimit(1)
            .minimumScaleFactor(0.6)
          // A plain, labeled button instead of a small pencil, so it's obvious the name can be changed.
          Button { isEditing = true } label: {
            Text("Change Name")
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(Brand.mint)
              .padding(.horizontal, 14)
              .frame(minHeight: 34)
              .background(.white.opacity(0.1), in: .capsule)
              .contentShape(.capsule)
          }
          .buttonStyle(.plain)
          .accessibilityHint("Changes what Dippy calls you")
        }
      } else {
        Button { isEditing = true } label: {
          Label("What should Dippy call you?", systemImage: "character.cursor.ibeam")
            .font(.headline)
            .foregroundStyle(Brand.mint)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
      }
    }
    .animation(.smooth, value: isEditing)
    .onAppear {
      if nickname.isEmpty, let first = DippyName.firstName(AccountStore.shared.account?.name) { nickname = first }
    }
  }

  private func finish() {
    nickname = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
    isEditing = false
  }
}
