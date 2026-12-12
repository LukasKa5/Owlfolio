import SwiftData
import SwiftUI

/// Your streak, the way Duolingo shows one (the flame, the week, the next milestone), and achievements with their outfits.
struct ProgressHubView: View {
  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Environment(ProgressStore.self) private var progress
  @Environment(QuoteStore.self) private var quotes
  @Environment(SubscriptionManager.self) private var subscription
  @Environment(Router.self) private var router
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      Group {
      ScrollView {
        VStack(alignment: .leading, spacing: 28) {
          streakCard
          AchievementsSection(achievements: Achievement.all(progress: progress, holdings: holdings, quotes: quotes.quotes, isPro: subscription.isPro))
        }
        .padding(20)
        .dipwiseReadableColumn()
        .frame(maxWidth: .infinity)
        .dipwiseNoSideScroll()
      }
      .background(Palette.canvas)
      .navigationTitle("Your Progress")
      .navigationBarTitleDisplayMode(.inline)
      .dipwiseSheetClose { dismiss() }
      }
      .dipwiseSheetBars()
    }
  }

  private var streakCard: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(spacing: 14) {
        Image(systemName: "flame.fill")
          .font(.system(size: 44))
          .foregroundStyle(progress.streak > 0 ? AnyShapeStyle(Palette.amber) : AnyShapeStyle(.tertiary))
        VStack(alignment: .leading, spacing: 2) {
          Text("\(progress.streak)-day streak")
            .font(.title2.bold())
          Text("Longest: \(progress.longestStreak) days")
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
        }
        Spacer()
        InfoButton(topic: .streak)
      }
      StreakWeek(progress: progress)
      if !progress.isBriefDoneToday {
        Button {
          dismiss()
          router.showsBrief = true
        } label: {
          Label("Do today's brief", systemImage: "play.fill")
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.dipwisePrimary)
      }
    }
    .padding(18)
    .cardStyle()
  }

}
