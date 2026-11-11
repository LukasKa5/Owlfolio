import Foundation
import Observation
import WidgetKit

/// Duolingo-style progress: daily streak, wisdom points (XP), levels, and counters for achievements.
@MainActor
@Observable
final class ProgressStore {
  enum Event {
    case brief
    case alertCreated
    case vote
    case journal
    case onboarding

    var points: Int {
      switch self {
      case .brief: 20
      case .alertCreated: 10
      case .vote: 5
      case .journal: 15
      case .onboarding: 50
      }
    }
  }

  struct Gain: Equatable {
    var points: Int
    var id = UUID()
  }

  private struct Stored: Codable {
    var checkIns: Set<String> = []
    var xp = 0
    var longestStreak = 0
    var votes = 0
    var journalEntries = 0
    var alertsCreated = 0
    var briefs = 0
    var lastBrief: Date?
  }

  /// Today's and recent days' activity, quests, chests and streak freezes. Kept apart from `Stored` so older saved
  /// progress keeps decoding as it is.
  private struct Daily: Codable {
    struct Day: Codable {
      var xp = 0
      var votes = 0
      var alerts = 0
      var brief = false
    }
    var days: [String: Day] = [:]
    var chests: Set<String> = []
    var freezes = 0
    var frozen: Set<String> = []
  }

  /// One of today's three quests.
  struct Quest: Identifiable, Equatable {
    var id: String
    var title: String
    var systemImage: String
    var current: Int
    var goal: Int
    var isDone: Bool { current >= goal }
  }

  /// Opening today's chest, for the celebration.
  struct Chest: Equatable {
    var xp: Int
    var freeze: Bool
    var id = UUID()
  }

  static let questXP = 10
  static let chestXP = 30
  static let maxFreezes = 2
  static let weeklyGoal = 300

  static let storageKey = "progressStore.v1"
  static let dailyKey = "progressStore.daily.v1"
  private static let key = storageKey
  private var stored: Stored
  private var daily: Daily
  /// The chest just opened, for its celebration.
  private(set) var lastChest: Chest?
  /// The most recent XP gain, for celebratory animations.
  private(set) var lastGain: Gain?

  init() {
    if let data = UserDefaults.standard.data(forKey: Self.key),
       let decoded = try? JSONDecoder().decode(Stored.self, from: data) {
      stored = decoded
    } else {
      stored = Stored()
    }
    if let data = UserDefaults.standard.data(forKey: Self.dailyKey), let decoded = try? JSONDecoder().decode(Daily.self, from: data) {
      daily = decoded
    } else {
      daily = Daily()
    }
    applyFreezes()
    // Progress made on another device arrives through iCloud; take it in.
    NotificationCenter.default.addObserver(forName: .settingsDidSync, object: nil, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated { self?.reload() }
    }
  }

  private func reload() {
    guard let data = UserDefaults.standard.data(forKey: Self.key),
          let decoded = try? JSONDecoder().decode(Stored.self, from: data), decoded.xp >= stored.xp else { return }
    stored = decoded
    if let data = UserDefaults.standard.data(forKey: Self.dailyKey), let synced = try? JSONDecoder().decode(Daily.self, from: data) {
      daily = synced
    }
  }

  // MARK: Streak

  private static func key(for date: Date) -> String {
    date.formatted(.iso8601.year().month().day())
  }

  /// Days in a row with a brief. Weekends are rest days, like the market's: a brief then still counts, but skipping
  /// one never breaks the streak. Today doesn't break it either until it's over.
  var streak: Int {
    let calendar = Calendar.current
    var day = Date.now
    var count = 0
    var isToday = true
    for _ in 0..<3660 {
      if isActive(on: day) {
        count += 1
      } else if !calendar.isDateInWeekend(day) && !isToday {
        break
      }
      isToday = false
      guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
      day = previous
    }
    return count
  }

  private func isActive(on date: Date) -> Bool {
    let key = Self.key(for: date)
    return stored.checkIns.contains(key) || daily.frozen.contains(key)
  }

  /// A day a streak freeze covered, shown as ice in the week strip.
  func wasFrozen(on date: Date) -> Bool { daily.frozen.contains(Self.key(for: date)) }

  var freezes: Int { daily.freezes }

  /// Missed weekdays since the last brief are covered by streak freezes, if there are enough of them, so one busy
  /// day doesn't end a long streak. Like Duolingo, a freeze is used up automatically.
  private func applyFreezes() {
    let calendar = Calendar.current
    var missed: [Date] = []
    var day = calendar.date(byAdding: .day, value: -1, to: .now) ?? .now
    for _ in 0..<7 {
      let key = Self.key(for: day)
      if stored.checkIns.contains(key) || daily.frozen.contains(key) { break }
      if !calendar.isDateInWeekend(day) { missed.append(day) }
      guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { return }
      day = previous
    }
    // Only when there was a streak to save, and enough freezes for every missed day.
    guard !missed.isEmpty, missed.count <= daily.freezes, stored.checkIns.contains(Self.key(for: day)) else { return }
    for date in missed { daily.frozen.insert(Self.key(for: date)) }
    daily.freezes -= missed.count
    saveDaily()
  }

  func wasCheckedIn(on date: Date) -> Bool { stored.checkIns.contains(Self.key(for: date)) }

  var isBriefDoneToday: Bool { stored.lastBrief.map { Calendar.current.isDateInToday($0) } ?? false }
  var longestStreak: Int { max(stored.longestStreak, streak) }

  /// Marks today as done.
  private func checkIn() {
    stored.checkIns.insert(Self.key(for: .now))
    stored.longestStreak = max(stored.longestStreak, streak)
  }

  // MARK: XP and levels

  var xp: Int { stored.xp }
  var level: Int { xp / 250 + 1 }
  var levelProgress: Double { Double(xp % 250) / 250 }
  var pointsToNextLevel: Int { 250 - xp % 250 }
  var xpIntoLevel: Int { xp % 250 }
  var xpForLevel: Int { 250 }

  var levelTitle: String {
    let titles = ["Owlet", "Fledgling", "Night Watcher", "Sharp Eye", "Patient Hunter", "Wise Owl", "Market Sage", "Grand Owl"]
    return titles[min(level - 1, titles.count - 1)]
  }

  func record(_ event: Event) {
    let before = Set(quests.filter(\.isDone).map(\.id))
    stored.xp += event.points
    var today = daily.days[Self.key(for: .now)] ?? Daily.Day()
    today.xp += event.points
    switch event {
    case .brief:
      stored.briefs += 1
      stored.lastBrief = .now
      today.brief = true
      checkIn()
    case .alertCreated:
      stored.alertsCreated += 1
      today.alerts += 1
    case .vote:
      stored.votes += 1
      today.votes += 1
    case .journal: stored.journalEntries += 1
    case .onboarding: checkIn()
    }
    daily.days[Self.key(for: .now)] = today
    var gained = event.points
    // Each quest finished just now pays its bonus; finishing all three opens today's chest.
    let finished = quests.filter { $0.isDone && !before.contains($0.id) }
    for quest in finished {
      gained += Self.questXP
      stored.xp += Self.questXP
      daily.days[Self.key(for: .now)]?.xp += Self.questXP
      ToastCenter.shared.show(String(localized: "Quest done: \(quest.title)"), systemImage: "checkmark.seal.fill")
    }
    if quests.allSatisfy(\.isDone), !daily.chests.contains(Self.key(for: .now)) {
      daily.chests.insert(Self.key(for: .now))
      stored.xp += Self.chestXP
      gained += Self.chestXP
      let freeze = daily.freezes < Self.maxFreezes
      if freeze { daily.freezes += 1 }
      lastChest = Chest(xp: Self.chestXP, freeze: freeze)
    }
    // Keep two weeks of days.
    let cutoff = Self.key(for: Calendar.current.date(byAdding: .day, value: -14, to: .now) ?? .now)
    daily.days = daily.days.filter { $0.key >= cutoff }
    lastGain = Gain(points: gained)
    saveDaily()
    save()
  }

  // MARK: Daily quests

  private var today: Daily.Day { daily.days[Self.key(for: .now)] ?? Daily.Day() }

  /// Three quests a day: the brief, plus two that change daily, some easy, some a stretch.
  var quests: [Quest] {
    let t = today
    let pool: [Quest] = [
      Quest(id: "votes3", title: String(localized: "Vote on 3 stocks"), systemImage: "hand.thumbsup.fill", current: t.votes, goal: 3),
      Quest(id: "alert", title: String(localized: "Set or tune an alert"), systemImage: "bell.badge.fill", current: t.alerts, goal: 1),
      Quest(id: "xp60", title: String(localized: "Earn 60 XP"), systemImage: "star.fill", current: t.xp, goal: 60),
      Quest(id: "votes5", title: String(localized: "Vote on 5 stocks"), systemImage: "person.3.fill", current: t.votes, goal: 5),
      Quest(id: "alerts2", title: String(localized: "Set 2 alerts"), systemImage: "scope", current: t.alerts, goal: 2),
      Quest(id: "xp90", title: String(localized: "Earn 90 XP"), systemImage: "sparkles", current: t.xp, goal: 90),
    ]
    let day = Int(Date.now.timeIntervalSince1970 / 86_400)
    let first = pool[day % pool.count]
    var second = pool[(day * 7 + 3) % pool.count]
    // Never two of the same kind on one day.
    let kind = { (quest: Quest) in quest.id.filter(\.isLetter) }
    var offset = 4
    while kind(second) == kind(first) {
      second = pool[(day * 7 + offset) % pool.count]
      offset += 1
    }
    return [Quest(id: "brief", title: String(localized: "Do today's brief"), systemImage: "sun.max.fill", current: t.brief ? 1 : 0, goal: 1),
            first, second]
  }

  var isChestOpenedToday: Bool { daily.chests.contains(Self.key(for: .now)) }

  // MARK: Weekly goal

  /// XP earned since Monday.
  var weeklyXP: Int {
    var calendar = Calendar(identifier: .iso8601)
    calendar.timeZone = .current
    guard let start = calendar.dateInterval(of: .weekOfYear, for: .now)?.start else { return 0 }
    let from = Self.key(for: start)
    return daily.days.filter { $0.key >= from }.reduce(0) { $0 + $1.value.xp }
  }

  private func saveDaily() {
    UserDefaults.standard.set(try? JSONEncoder().encode(daily), forKey: Self.dailyKey)
  }

  // MARK: Counters

  var votes: Int { stored.votes }
  var journalEntries: Int { stored.journalEntries }
  var alertsCreated: Int { stored.alertsCreated }
  var briefs: Int { stored.briefs }

  private func save() {
    UserDefaults.standard.set(try? JSONEncoder().encode(stored), forKey: Self.key)
    ProgressSnapshot(streak: streak, lastBrief: stored.lastBrief, level: level, levelTitle: levelTitle).save()
    WidgetCenter.shared.reloadAllTimelines()
    Task { await NotificationManager.scheduleBriefReminders(streak: streak, skipToday: isBriefDoneToday) }
  }
}
