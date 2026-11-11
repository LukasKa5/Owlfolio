import SwiftData
import SwiftUI

/// Streak calendar, level, achievements with their outfits, and the Dip Journal's track record.
struct ProgressHubView: View {
  @Query(sort: \Holding.addedAt) private var holdings: [Holding]
  @Query(sort: \PriceAlert.journalDate, order: .reverse) private var alerts: [PriceAlert]
  @Environment(ProgressStore.self) private var progress
  @Environment(QuoteStore.self) private var quotes
  @Environment(Router.self) private var router
  @Environment(\.dismiss) private var dismiss

  private var journal: [PriceAlert] { alerts.filter { $0.journalAction != nil && $0.holding != nil } }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 28) {
          streakCard
          QuestsCard(progress: progress)
          levelCard
          AchievementsSection(achievements: Achievement.all(progress: progress, holdings: holdings, quotes: quotes.quotes))
          journalSection
        }
        .padding(20)
        .dipwiseReadableColumn()
        .frame(maxWidth: .infinity)
      }
      .background(Palette.canvas)
      .navigationTitle("Your Progress")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Close", systemImage: "xmark") { dismiss() }
        }
      }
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
          // Streak freezes: earned from the daily chest, used up automatically on a missed weekday.
          Label(progress.freezes == 1 ? "1 streak freeze ready" : "\(progress.freezes) streak freezes ready", systemImage: "snowflake")
            .font(.caption.weight(.semibold))
            .foregroundStyle(progress.freezes > 0 ? AnyShapeStyle(.cyan) : AnyShapeStyle(Palette.secondaryText))
        }
        Spacer()
        InfoButton(topic: .streak)
      }
      WeekStrip(progress: progress)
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

  private var levelCard: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        LivelyOwl().frame(width: 44, height: 50)
        VStack(alignment: .leading, spacing: 2) {
          Text("Level \(progress.level)")
            .font(.headline)
          Text(progress.levelTitle)
            .font(.subheadline)
            .foregroundStyle(Palette.secondaryText)
        }
        Spacer()
        Text("\(progress.xpIntoLevel) / \(progress.xpForLevel) XP")
          .font(.headline.monospacedDigit())
          .foregroundStyle(Palette.amberText)
      }
      ProgressView(value: progress.levelProgress)
        .tint(Palette.amber)
      Text("Earn XP by doing your daily brief, setting plans, voting, and logging decisions.")
        .font(.caption)
        .foregroundStyle(Palette.secondaryText)
    }
    .padding(18)
    .cardStyle()
  }

  private var journalSection: some View {
    let buys = journal.filter { $0.journalAction == .bought && $0.journalPrice > 0 }
    let returns = buys.compactMap { alert in quotes[alert.symbol].map { $0.price / alert.journalPrice - 1 } }
    return VStack(alignment: .leading, spacing: 14) {
      SectionHeader(title: "Dip Journal", subtitle: "What you did when your alerts fired") { InfoButton(topic: .dipJournal) }
      if journal.isEmpty {
        EmptyHint(systemImage: "book.closed", text: "When an alert fires, log whether you bought, sold, held, or skipped. Your own track record appears here.")
      } else {
        if !returns.isEmpty {
          HStack(spacing: 12) {
            MiniStat(title: "Your dip buys", value: (returns.reduce(0, +) / Double(returns.count)).formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())),
                     color: returns.reduce(0, +) >= 0 ? Palette.gain : Palette.loss)
            MiniStat(title: "In profit", value: (Double(returns.filter { $0 > 0 }.count) / Double(returns.count)).formatted(.percent.precision(.fractionLength(0))))
            MiniStat(title: "Decisions", value: "\(journal.count)")
          }
        }
        VStack(spacing: 0) {
          ForEach(journal.prefix(10)) { alert in
            HStack(spacing: 12) {
              TickerBadge(symbol: alert.symbol, size: 36)
              VStack(alignment: .leading, spacing: 2) {
                Text("\(alert.journalAction?.title ?? "") \(alert.symbol)")
                  .font(.headline)
                Text(alert.summary(for: quotes[alert.symbol]))
                  .font(.caption)
                  .foregroundStyle(Palette.secondaryText)
              }
              Spacer()
              if alert.journalPrice > 0, let quote = quotes[alert.symbol] {
                VStack(alignment: .trailing, spacing: 2) {
                  Text("at \(quote.formatted(alert.journalPrice))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Palette.secondaryText)
                  ChangeBadge(change: quote.price / alert.journalPrice - 1)
                    .font(.caption)
                }
              }
            }
            .padding(14)
            .accessibilityElement(children: .combine)
          }
        }
        .cardStyle()
      }
    }
  }
}

/// The last seven days, marked with flames or empty circles.
private struct WeekStrip: View {
  var progress: ProgressStore

  var body: some View {
    let calendar = Calendar.current
    let days = (0..<7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: .now) }
    HStack {
      ForEach(days, id: \.self) { day in
        VStack(spacing: 6) {
          Text(day, format: .dateTime.weekday(.narrow))
            .font(.caption.weight(.semibold))
            .foregroundStyle(Palette.secondaryText)
          Group {
            if progress.wasCheckedIn(on: day) {
              Image(systemName: "flame.fill").foregroundStyle(Palette.amber)
            } else if progress.wasFrozen(on: day) {
              Image(systemName: "snowflake").foregroundStyle(.cyan)
            } else {
              Image(systemName: "circle").foregroundStyle(.quaternary)
            }
          }
          .font(.title3)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide)))
        .accessibilityValue(progress.wasCheckedIn(on: day) ? "Done" : progress.wasFrozen(on: day) ? "Covered by a streak freeze" : "Missed")
      }
    }
  }
}

/// Today's three quests, the chest they open, and the week's XP goal: small, clear reasons to come back tomorrow.
struct QuestsCard: View {
  var progress: ProgressStore
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    let quests = progress.quests
    let done = quests.filter(\.isDone).count
    VStack(alignment: .leading, spacing: 14) {
      HStack(alignment: .firstTextBaseline) {
        Text("Daily Quests")
          .font(.title3.bold())
          .accessibilityAddTraits(.isHeader)
        Spacer()
        Text("New quests tomorrow")
          .font(.caption.weight(.semibold))
          .foregroundStyle(Palette.secondaryText)
      }
      ForEach(quests) { quest in
        HStack(spacing: 12) {
          Image(systemName: quest.isDone ? "checkmark.circle.fill" : quest.systemImage)
            .font(.title3)
            .foregroundStyle(quest.isDone ? AnyShapeStyle(Palette.buy) : AnyShapeStyle(Palette.amber))
            .frame(width: 32)
          VStack(alignment: .leading, spacing: 6) {
            HStack {
              Text(quest.title)
                .font(.subheadline.weight(.semibold))
                .strikethrough(quest.isDone, color: Palette.secondaryText)
              Spacer()
              Text("+\(ProgressStore.questXP) XP")
                .font(.caption.weight(.bold))
                .foregroundStyle(quest.isDone ? AnyShapeStyle(Palette.buy) : AnyShapeStyle(Palette.amberText))
            }
            ProgressView(value: Double(min(quest.current, quest.goal)), total: Double(quest.goal))
              .tint(quest.isDone ? Palette.buy : Palette.amber)
          }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(min(quest.current, quest.goal)) of \(quest.goal)")
      }
      // The chest: closed until all three are done, then open with its reward.
      HStack(spacing: 12) {
        Image(systemName: progress.isChestOpenedToday ? "gift.fill" : "gift")
          .font(.title2)
          .foregroundStyle(progress.isChestOpenedToday ? AnyShapeStyle(Palette.amber) : AnyShapeStyle(.secondary))
          .symbolEffect(.bounce, value: progress.isChestOpenedToday && !reduceMotion)
          .frame(width: 32)
        VStack(alignment: .leading, spacing: 2) {
          Text(progress.isChestOpenedToday ? "Chest opened!" : "\(done) of 3 quests done")
            .font(.subheadline.weight(.semibold))
          Text(progress.isChestOpenedToday ? "+\(ProgressStore.chestXP) XP, and a streak freeze if you had room for one."
               : "Finish all three for +\(ProgressStore.chestXP) XP and a streak freeze.")
            .font(.caption)
            .foregroundStyle(Palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .padding(12)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(Palette.amber.opacity(0.12), in: .rect(cornerRadius: 14))
      Divider()
      VStack(alignment: .leading, spacing: 6) {
        HStack {
          Label("This week", systemImage: "calendar")
            .font(.subheadline.weight(.semibold))
          Spacer()
          Text("\(progress.weeklyXP) / \(ProgressStore.weeklyGoal) XP")
            .font(.subheadline.weight(.bold).monospacedDigit())
            .foregroundStyle(progress.weeklyXP >= ProgressStore.weeklyGoal ? AnyShapeStyle(Palette.buy) : AnyShapeStyle(Palette.amberText))
        }
        ProgressView(value: Double(min(progress.weeklyXP, ProgressStore.weeklyGoal)), total: Double(ProgressStore.weeklyGoal))
          .tint(Palette.buy)
      }
      .accessibilityElement(children: .combine)
    }
    .padding(18)
    .cardStyle()
  }
}
