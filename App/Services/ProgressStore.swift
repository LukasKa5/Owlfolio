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

  /// Today's and recent days' activity, for the daily quests. Kept apart from `Stored` so older saved progress keeps
  /// decoding as it is.
  private struct Daily: Codable {
    struct Day: Codable {
      var xp = 0
      var votes = 0
      var alerts = 0
      var brief = false
    }
    var days: [String: Day] = [:]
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

  static let questXP = 10

  static let storageKey = "progressStore.v1"
  static let dailyKey = "progressStore.daily.v1"
  private static let key = storageKey
  private var stored: Stored
  private var daily: Daily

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
    return stored.checkIns.contains(key)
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
    // Each quest finished just now pays its bonus.
    let finished = quests.filter { $0.isDone && !before.contains($0.id) }
    for quest in finished {
      gained += Self.questXP
      stored.xp += Self.questXP
      daily.days[Self.key(for: .now)]?.xp += Self.questXP
      ToastCenter.shared.show(String(localized: "Quest done: \(quest.title)"), systemImage: "checkmark.seal.fill")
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

  /// Three quests a day: the brief, one vote quest and one alert quest, easier or harder from day to day.
  var quests: [Quest] {
    let t = today
    let pool: [Quest] = [
      Quest(id: "votes3", title: String(localized: "Vote on 3 stocks"), systemImage: "hand.thumbsup.fill", current: t.votes, goal: 3),
      Quest(id: "alert", title: String(localized: "Set or tune an alert"), systemImage: "bell.badge.fill", current: t.alerts, goal: 1),
      Quest(id: "votes5", title: String(localized: "Vote on 5 stocks"), systemImage: "person.3.fill", current: t.votes, goal: 5),
      Quest(id: "alerts2", title: String(localized: "Set 2 alerts"), systemImage: "scope", current: t.alerts, goal: 2),
    ]
    let day = Int(Date.now.timeIntervalSince1970 / 86_400)
    let vote = pool[day % 2 == 0 ? 0 : 2]
    let alert = pool[day % 3 == 0 ? 3 : 1]
    return [Quest(id: "brief", title: String(localized: "Do today's brief"), systemImage: "sun.max.fill", current: t.brief ? 1 : 0, goal: 1),
            vote, alert]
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
