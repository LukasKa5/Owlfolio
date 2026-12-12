import Foundation
import Observation
import WidgetKit

/// Progress kept simple: the daily brief streak, and the counters behind the achievements. (XP is still counted
/// quietly for older widgets, but no longer shown.)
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

  /// Today's and recent days' activity. Kept apart from `Stored` so older saved progress keeps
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

    #if DEBUG
    // Development only: `-demoStreak 12` gives the demo a streak of that many days, for screenshots.
    let arguments = ProcessInfo.processInfo.arguments
    if let index = arguments.firstIndex(of: "-demoStreak"), arguments.indices.contains(index + 1), let days = Int(arguments[index + 1]) {
      stored.checkIns = Set((0..<days).compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: .now) }.map { Self.key(for: $0) })
      stored.longestStreak = max(stored.longestStreak, days)
    }
    #endif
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

  /// Days in a row with a brief. Every day counts, weekends too (the weekend brief recaps the week), and one day
  /// missed starts it again from 0. Today doesn't break it until it's over.
  var streak: Int {
    let calendar = Calendar.current
    var day = Date.now
    var count = 0
    var isToday = true
    for _ in 0..<3660 {
      if isActive(on: day) {
        count += 1
      } else if !isToday {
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

  #if DEBUG
  /// Development only: today's brief not done yet, so the brief and its streak moment can be tested again. Changes
  /// the running store itself (on the Mac too), then saves.
  func resetTodayForTesting() {
    stored.checkIns.remove(Self.key(for: .now))
    stored.lastBrief = nil
    daily.days[Self.key(for: .now)] = nil
    saveDaily()
    save()
  }
  #endif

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
    let gained = event.points
    // Keep two weeks of days.
    let cutoff = Self.key(for: Calendar.current.date(byAdding: .day, value: -14, to: .now) ?? .now)
    daily.days = daily.days.filter { $0.key >= cutoff }
    lastGain = Gain(points: gained)
    saveDaily()
    save()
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
