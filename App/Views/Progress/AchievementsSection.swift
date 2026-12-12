import SwiftUI
import WidgetKit

/// Achievements and Dippy's outfits as one thing: every habit worth building is a badge, and the biggest ones dress
/// Dippy. A tile shows the reward itself, Dippy wearing it, so it's clear what each goal earns; once it's unlocked, one
/// tap puts it on, and he wears it everywhere, on widgets and Apple Watch too. The top hat comes with Pro.
struct AchievementsSection: View {
  var achievements: [Achievement]
  @Environment(SubscriptionManager.self) private var subscription
  @State private var equipped = DippyOutfit.equipped
  @State private var selected: Achievement?
  @State private var cheers = 0
  @State private var showsPaywall = false
  /// Unlock with Pro in an achievement's sheet: the Pro offer opens here once that sheet has closed. Opened from inside
  /// that sheet instead, it would be closed again a moment later, when the system rebuilds the sheet under it.
  @State private var opensPaywallAfterSheet = false

  /// The habits, plus Pro, which earns the top hat.
  private var items: [Achievement] {
    achievements
  }

  var body: some View {
    let unlocked = items.filter(\.isUnlocked).count
    VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Achievements", subtitle: "\(unlocked) of \(items.count) unlocked · each outfit is a reward")
      wearing
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12)], spacing: 12) {
        ForEach(items) { item in
          tile(item)
        }
      }
      flags
    }
    .sensoryFeedback(.success, trigger: cheers)
    .dipwiseSheet(item: $selected, onDismiss: {
      guard opensPaywallAfterSheet else { return }
      opensPaywallAfterSheet = false
      showsPaywall = true
    }) { item in
      AchievementDetail(achievement: item, equipped: $equipped, onWear: wear) {
        opensPaywallAfterSheet = true
        selected = nil
      }
      .dipwiseMacSheet(width: 460, height: 620)
      .presentationDetents([.large])
      .dipwiseGrabber()
    }
  }

  private var wearing: some View {
    HStack(spacing: 16) {
      LivelyOwl(greeting: .blush)
        .environment(\.dippyOutfit, equipped)
        .frame(width: 80, height: 92)
        .id(equipped)
      VStack(alignment: .leading, spacing: 4) {
        Text(equipped == .none ? String(localized: "Just Dippy")
             : equipped.flag != nil ? String(localized: "Wearing the \(equipped.title) cap")
             : String(localized: "Wearing the \(equipped.title)"))
          .font(.headline)
        Text(equipped == .christmasHat ? "Winter mode is on: it's snowing on your portfolio card on Home. Take the hat off to stop it."
             : "Unlock an achievement to earn its outfit. Dippy wears it in the app, on widgets, and on your wrist.")
          .font(.subheadline)
          .foregroundStyle(Palette.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
        if equipped != .none {
          Button("Take It Off") { wear(.none) }
            .font(.subheadline.weight(.semibold))
            .padding(.top, 2)
        }
      }
      Spacer(minLength: 0)
    }
    .padding(16)
    .cardStyle()
  }

  private func tile(_ item: Achievement) -> some View {
    let reward = DippyOutfit.reward(for: item.id)
    let isWorn = reward != nil && reward == equipped
    return Button {
      selected = item
    } label: {
      VStack(spacing: 8) {
        Group {
          if let reward {
            OwlMark()
              .environment(\.dippyOutfit, reward)
              .frame(width: 56, height: 64)
              .opacity(item.isUnlocked ? 1 : 0.35)
          } else {
            ZStack {
              Circle()
                .fill(item.isUnlocked ? AnyShapeStyle(Palette.amber) : AnyShapeStyle(.quaternary))
              Image(systemName: item.systemImage)
                .font(.title2)
                .foregroundStyle(item.isUnlocked ? AnyShapeStyle(.white) : AnyShapeStyle(Palette.secondaryText))
            }
            .frame(width: 56, height: 56)
            .frame(height: 64)
          }
        }
        .overlay(alignment: .topTrailing) {
          if !item.isUnlocked {
            Image(systemName: reward?.requiresPro == true ? "crown.fill" : "lock.fill")
              .font(.caption.weight(.bold))
              .foregroundStyle(reward?.requiresPro == true ? Palette.amber : .secondary)
          }
        }
        Text(item.title)
          .font(.caption.weight(.semibold))
          .multilineTextAlignment(.center)
          .lineLimit(2, reservesSpace: true)
          .dipwiseScale(0.8)
        if item.levels > 1 {
          HStack(spacing: 2) {
            ForEach(0..<item.levels, id: \.self) { index in
              Image(systemName: index < item.level ? "star.fill" : "star")
                .font(.caption2.weight(.bold))
                .foregroundStyle(index < item.level ? AnyShapeStyle(Palette.amber) : AnyShapeStyle(.tertiary))
            }
          }
          .accessibilityHidden(true)
        }
        if item.isUnlocked && (item.isMastered || reward != nil && !isWorn) {
          Text(isWorn ? "Wearing" : (reward == nil || item.isMastered && isWorn ? "Mastered" : "Tap to wear"))
            .font(.caption.weight(.bold))
            .foregroundStyle(isWorn ? Palette.buy : .secondary)
        } else if item.isUnlocked && isWorn {
          Text("Wearing")
            .font(.caption.weight(.bold))
            .foregroundStyle(Palette.buy)
        } else {
          ProgressView(value: item.progress)
            .tint(Palette.amber)
            .padding(.horizontal, 14)
        }
      }
      .frame(maxWidth: .infinity)
      .padding(.vertical, 12)
      .cardStyle(cornerRadius: 18)
      .overlay {
        RoundedRectangle(cornerRadius: 18).strokeBorder(isWorn ? Palette.green : .clear, lineWidth: 2.5)
      }
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(item.title)
    .accessibilityValue(item.isUnlocked ? "\(isWorn ? String(localized: "Wearing its outfit") : String(localized: "Unlocked")). \(item.progressLabel)" : "\(item.detail). \(item.progressLabel)")
  }

  /// Pro members can wear their country's cap.
  private var flags: some View {
    VStack(alignment: .leading, spacing: 12) {
      SectionHeader(title: "Your Country's Cap", subtitle: "Dippy, from wherever you invest") {
        if !subscription.isPro { ProBadge() }
      }
      .padding(.top, 10)
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 10)], spacing: 10) {
        ForEach(DippyOutfit.flags) { flag in
          let isWorn = equipped == flag
          Button {
            if subscription.isPro {
              wear(isWorn ? .none : flag)
            } else {
              showsPaywall = true
            }
          } label: {
            VStack(spacing: 6) {
              OwlMark()
                .environment(\.dippyOutfit, flag)
                .frame(width: 60, height: 54)
              Text(flag.title)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .dipwiseScale(0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .cardStyle(cornerRadius: 16)
            .overlay {
              RoundedRectangle(cornerRadius: 16).strokeBorder(isWorn ? Palette.green : .clear, lineWidth: 2.5)
            }
          }
          .buttonStyle(.plain)
          .accessibilityLabel(flag.title)
          .accessibilityValue(isWorn ? "Wearing" : (subscription.isPro ? "" : "Pro"))
        }
      }
    }
    .dipwiseSheet(isPresented: $showsPaywall) { PaywallView() }
  }

  private func wear(_ outfit: DippyOutfit) {
    withAnimation(.bouncy) { equipped = outfit }
    DippyOutfit.equipped = outfit
    if outfit != .none {
      cheers += 1
      OwlCue.shared.play(.blush)
    }
    WidgetCenter.shared.reloadAllTimelines()
  }
}

/// One achievement, built like every sheet in the app: a title bar with the X, then cards. The reward first, as
/// big as Dippy can be, then what it takes and how close you are, then one button.
private struct AchievementDetail: View {
  var achievement: Achievement
  @Binding var equipped: DippyOutfit
  var onWear: (DippyOutfit) -> Void
  var onUnlock: () -> Void
  @Environment(\.dismiss) private var dismiss

  private var reward: DippyOutfit? { DippyOutfit.reward(for: achievement.id) }

  var body: some View {
    NavigationStack {
      Group {
      ScrollView {
        VStack(spacing: 16) {
          hero
          progressCard
          Text(achievement.explanation)
            .font(.body)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .cardStyle()
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 24)
      }
      .background(Palette.canvas)
      .foregroundStyle(Color.primary)
      .safeAreaInset(edge: .bottom, spacing: 0) { action }
      .navigationTitle(achievement.title)
      #if os(iOS)
      .navigationBarTitleDisplayMode(.inline)
      #endif
      .dipwiseSheetClose { dismiss() }
      }
      .dipwiseSheetBars()
    }
  }

  /// The reward on the app's navy, the way Dippy appears on Home.
  private var hero: some View {
    VStack(spacing: 12) {
      Group {
        if let reward {
          LivelyOwl(greeting: achievement.isUnlocked ? .blush : nil)
            .environment(\.dippyOutfit, reward)
            .frame(width: 128, height: 148)
            .saturation(achievement.isUnlocked ? 1 : 0.2)
            .opacity(achievement.isUnlocked ? 1 : 0.7)
        } else {
          Image(systemName: achievement.systemImage)
            .font(.system(size: 52, weight: .semibold))
            .foregroundStyle(achievement.isUnlocked ? Brand.owlInk : .white.opacity(0.6))
            .frame(width: 110, height: 110)
            .background(achievement.isUnlocked ? AnyShapeStyle(Palette.amber) : AnyShapeStyle(.white.opacity(0.1)), in: .circle)
        }
      }
      .accessibilityHidden(true)
      if let reward {
        Label(achievement.isUnlocked ? "Reward: the \(reward.title)" : "Earns the \(reward.title)",
              systemImage: achievement.isUnlocked ? "checkmark.seal.fill" : "lock.fill")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(achievement.isUnlocked ? Brand.mint : .white.opacity(0.85))
      }
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, 22)
    .heroCardStyle()
  }

  private var progressCard: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(achievement.detail)
        .font(.headline)
        .fixedSize(horizontal: false, vertical: true)
      ProgressView(value: achievement.progress)
        .tint(achievement.isUnlocked ? Palette.buy : Palette.amber)
        .accessibilityHidden(true)
      HStack {
        Text(achievement.progressLabel)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(achievement.isUnlocked ? AnyShapeStyle(Palette.buy) : AnyShapeStyle(Palette.secondaryText))
        Spacer()
        if achievement.levels > 1 {
          HStack(spacing: 3) {
            ForEach(0..<achievement.levels, id: \.self) { index in
              Image(systemName: index < achievement.level ? "star.fill" : "star")
                .font(.footnote.weight(.bold))
                .foregroundStyle(index < achievement.level ? AnyShapeStyle(Palette.amber) : AnyShapeStyle(.tertiary))
            }
          }
          .accessibilityElement()
          .accessibilityLabel(Text("Level \(achievement.level) of \(achievement.levels)"))
        }
      }
    }
    .padding(18)
    .frame(maxWidth: .infinity, alignment: .leading)
    .cardStyle()
    .accessibilityElement(children: .combine)
  }

  @ViewBuilder private var action: some View {
    if let reward, achievement.isUnlocked || reward.requiresPro {
      Button {
        if achievement.isUnlocked {
          onWear(equipped == reward ? .none : reward)
        } else {
          onUnlock()
        }
      } label: {
        Text(!achievement.isUnlocked ? "Unlock with Pro" : equipped == reward ? "Take It Off" : "Wear the \(reward.title)")
          .font(.headline)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 6)
      }
      .buttonStyle(.dipwisePrimary)
      .padding(.horizontal, 20)
      .padding(.top, 10)
      .padding(.bottom, 8)
      .background(Palette.canvas)
    }
  }
}
