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
  @State private var showsRename = false
  @State private var showsSignOut = false
  @State private var showsDelete = false
  @State private var draftName = ""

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
        Text("Your account is kept only on this iPhone. Dipwise works the same without it.")
          .font(.footnote)
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
          .padding(.horizontal, 12)
      }
      .padding(20)
      .frame(maxWidth: 600)
      .frame(maxWidth: .infinity)
    }
    .background(Palette.canvas)
    .navigationTitle("Profile")
    .navigationBarTitleDisplayMode(.inline)
    .sheet(isPresented: $showsPaywall) { PaywallView() }
    .sheet(isPresented: $showsProgress) { ProgressHubView() }
    .manageSubscriptionsSheet(isPresented: $showsManage)
    .alert("Your Name", isPresented: $showsRename) {
      TextField("Name", text: $draftName)
      Button("Save") { AccountStore.shared.rename(to: draftName) }
      Button("Cancel", role: .cancel) {}
    }
    .confirmationDialog("Sign out of Dipwise?", isPresented: $showsSignOut, titleVisibility: .visible) {
      Button("Sign Out", role: .destructive) { AccountStore.shared.signOut() }
    } message: {
      Text("Your stocks, plans, and alerts stay on this iPhone.")
    }
    .confirmationDialog("Delete your account?", isPresented: $showsDelete, titleVisibility: .visible) {
      Button("Delete Account", role: .destructive) { AccountStore.shared.signOut() }
    } message: {
      Text("Your name, email, and account ID are erased from this iPhone. Your stocks, plans, and alerts stay. A subscription continues until you cancel it in Manage Subscription.")
    }
  }

  // MARK: Hero

  private var hero: some View {
    VStack(spacing: 14) {
      ProfileAvatar(size: 96)
      if let account {
        VStack(spacing: 4) {
          Button {
            draftName = account.name ?? ""
            showsRename = true
          } label: {
            HStack(spacing: 6) {
              Text(account.displayName)
                .font(.title2.bold())
              Image(systemName: "pencil")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.6))
            }
          }
          .buttonStyle(.plain)
          .accessibilityHint("Changes your name")
          if let email = account.email {
            Text(email)
              .font(.subheadline)
              .foregroundStyle(.white.opacity(0.7))
          }
        }
        HStack(spacing: 8) {
          Label(account.provider == .apple ? "Signed in with Apple" : "Signed in with Google",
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
          Text("Make it yours")
            .font(.title2.bold())
          Text("Sign in if you'd like to. Everything works without an account.")
            .font(.subheadline)
            .foregroundStyle(.white.opacity(0.7))
            .multilineTextAlignment(.center)
        }
        SignInButtons(isOnDark: true)
          .frame(maxWidth: 360)
      }
    }
    .frame(maxWidth: .infinity)
    .padding(24)
    .heroCardStyle()
  }

  // MARK: Stats

  private var stats: some View {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
      stat("\(progress.level)", "Level")
      stat("\(progress.streak)", "Streak")
      stat("\(holdings.count)", "Stocks")
      stat("\(activeAlerts)", "Alerts")
    }
  }

  private func stat(_ value: String, _ title: LocalizedStringKey) -> some View {
    VStack(spacing: 4) {
      Text(value)
        .font(.title3.bold().monospacedDigit())
        .lineLimit(1)
        .minimumScaleFactor(0.6)
      Text(title)
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, 14)
    .cardStyle(cornerRadius: 18)
    .accessibilityElement(children: .combine)
  }

  // MARK: Plan

  private var planCard: some View {
    Button {
      if subscription.isPro { showsManage = true } else { showsPaywall = true }
    } label: {
      row(subscription.isPro ? "Dipwise Pro" : "Upgrade to Dipwise Pro",
          detail: subscription.isPro ? "Manage your subscription" : "Every alert, your odds, and the full flock",
          systemImage: "crown.fill", tint: Palette.amber)
        .padding(16)
        .cardStyle()
    }
    .buttonStyle(.plain)
  }

  // MARK: Links

  private var links: some View {
    VStack(spacing: 0) {
      Button {
        showsProgress = true
      } label: {
        row("Progress and Achievements", detail: progress.levelTitle.isEmpty ? nil : LocalizedStringKey(progress.levelTitle),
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
            .foregroundStyle(.secondary)
        }
      }
      Spacer(minLength: 8)
      Image(systemName: "chevron.forward")
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.tertiary)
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

/// The person's initials on the icon's navy, or Dippy until they've signed in.
struct ProfileAvatar: View {
  var size: CGFloat

  var body: some View {
    let initials = AccountStore.shared.account?.initials ?? ""
    ZStack {
      Circle().fill(LinearGradient(colors: [Brand.nightTop, Brand.nightBottom], startPoint: .top, endPoint: .bottom))
      if initials.isEmpty {
        OwlMark()
          .frame(width: size * 0.6, height: size * 0.68)
      } else {
        Text(initials)
          .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
          .foregroundStyle(.white)
      }
    }
    .frame(width: size, height: size)
    .overlay { Circle().strokeBorder(Brand.mint.opacity(0.7), lineWidth: max(1.5, size * 0.025)) }
    .accessibilityHidden(true)
  }
}
