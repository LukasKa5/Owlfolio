import AppIntents
import StoreKit
import SwiftData
import SwiftUI
import UserNotifications

struct SettingsView: View {
  @AppStorage("appearanceMode") private var appearance: AppearanceMode = .system
  @AppStorage(AlertSettings.headsUpEnabledKey) private var headsUpEnabled = false
  @AppStorage(AlertSettings.headsUpThresholdKey) private var headsUpThreshold = 0.03
  @AppStorage(AlertSettings.bigDaysKey) private var bigDays = true
  @AppStorage(DividendNotices.enabledKey) private var dividendNotices = true
  @AppStorage(WeeklyReportNotice.enabledKey) private var weeklyReport = true
  @AppStorage(AlertSettings.shareWithFlockKey) private var shareWithFlock = false
  @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = true
  @AppStorage(AlertSettings.baseCurrencyKey) private var baseCurrency = AlertSettings.defaultBaseCurrency
  @AppStorage(AlertSettings.cashBalanceKey) private var cash = 0.0
  @AppStorage(AlertSettings.quietHoursKey) private var quietAlerts = false
  @Environment(QuoteStore.self) private var quotes
  @Environment(Router.self) private var router
  @Environment(ProgressStore.self) private var progress
  @AppStorage(AlertSettings.briefReminderKey) private var briefReminder = true
  @AppStorage(AlertSettings.showsBriefKey) private var showsBrief = true
  @AppStorage(AlertSettings.briefReminderMinutesKey) private var briefMinutes = AlertSettings.defaultBriefMinutes
  @Environment(SubscriptionManager.self) private var subscription
  @Environment(FlockService.self) private var flock
  @Environment(\.modelContext) private var modelContext
  @Environment(\.openURL) private var openURL
  @Environment(\.requestReview) private var requestReview
  @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
  #if DEBUG
  @State private var showsShowcaseRestart = false
  #endif
  @State private var showsPaywall = Router.startSheet == "paywall"
  /// The locked feature whose explainer is showing.
  @State private var tour: LockedFeature?
  @State private var showsImport = false
  @State private var showsManageSubscription = false
  @State private var showsRedeemCode = false
  @State private var isRestoring = false
  /// Development only: `-show profile` opens straight onto the profile, for screenshots.
  @State private var showsProfile = Router.startSheet == "profile"

  private var appVersion: String {
    let info = Bundle.main.infoDictionary
    return "\(info?["CFBundleShortVersionString"] as? String ?? "1.0") (\(info?["CFBundleVersion"] as? String ?? "1"))"
  }

  @AppStorage(AppLanguage.key) private var language = ""
  @State private var showsLanguageNote = false

  @State private var exportURL: URL?
  @State private var showsDeleteAll = false
  var body: some View {
    NavigationStack {
      ScrollViewReader { reader in
      Form {
        Group {
          profileSection.id(SettingsSection.profile)
          proAdSection
        notificationsSection.id(SettingsSection.alerts)
        briefSection.id(SettingsSection.brief)
        portfolioSection.id(SettingsSection.portfolio)
        flockSection.id(SettingsSection.flock)
        appearanceSection.id(SettingsSection.appearance)
        siriSection.id(SettingsSection.siri)
        yourDataSection.id(SettingsSection.data)
        supportSection.id(SettingsSection.support)
        aboutSection
        #if DEBUG
        developerSection
        #endif
        }
        .dipwiseRows()
      }
      .dipwiseListStyle()
      .navigationDestination(isPresented: $showsProfile) { ProfileView() }
      .navigationLinkIndicatorVisibility(.hidden)
      // Dippy can point to a section; scroll there once the tab is showing.
      .task(id: router.settingsSection) {
        guard let section = router.settingsSection else { return }
        try? await Task.sleep(for: .milliseconds(350))
        withAnimation(.smooth) { reader.scrollTo(section, anchor: .top) }
        router.settingsSection = nil
      }
      }
      .navigationTitle("Settings")
      .alert("Language changed", isPresented: $showsLanguageNote) {
        #if os(macOS)
        Button("Quit Owlfolio") { NSApp.terminate(nil) }
        Button("Later", role: .cancel) {}
        #else
        Button("OK", role: .cancel) {}
        #endif
      } message: {
        #if os(macOS)
        Text("Quit Owlfolio and open it again to see it in the new language.")
        #else
        Text("To switch, close Owlfolio completely: swipe up from the bottom, swipe Owlfolio away, then open it again.")
        #endif
      }
      .dipwiseSheet(isPresented: $showsPaywall) { PaywallView() }
    .dipwiseSheet(item: $tour) { ProFeatureTour(feature: $0) }
      .dipwiseSheet(isPresented: $showsImport) { ImportPortfolioView() }
      .dipwiseManageSubscriptions(isPresented: $showsManageSubscription)
      .offerCodeRedemption(isPresented: $showsRedeemCode)
      .task { notificationStatus = await NotificationManager.authorizationStatus() }
    }
  }

  // MARK: Sections

  /// Only for people who don't have Pro yet.
  @ViewBuilder
  private var proAdSection: some View {
    if !subscription.isPro {
      Section {
        ProAdCard { showsPaywall = true }
          .dipwiseBareRow()
      }
    }
  }

  private var notificationsSection: some View {
    Section {
      HStack {
        Label("Notifications", systemImage: "bell.badge")
        Spacer()
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral:
          Text("On").foregroundStyle(Palette.secondaryText)
        case .denied:
          Button("Turn On in Settings") {
            #if os(iOS)
            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
            #else
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.notifications") { openURL(url) }
            #endif
          }
        default:
          Button("Allow") {
            Task {
              await NotificationManager.requestAuthorization()
              notificationStatus = await NotificationManager.authorizationStatus()
            }
          }
        }
      }
      // Early warning is Pro, as on a stock's alerts: for everyone else it stays off and offers Pro when turned on.
      Toggle(isOn: Binding(get: { subscription.isPro && headsUpEnabled },
                           set: { isOn in if subscription.isPro { headsUpEnabled = isOn } else if isOn { tour = .headsUp } })) {
        Label {
          VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
              Text("Early warning")
              if !subscription.isPro { ProBadge() }
            }
            Text("A nudge when a stock is within \(headsUpThreshold.formatted(.percent.precision(.fractionLength(0)))) of your plan, before it gets there.")
              .font(.caption)
              .foregroundStyle(Palette.secondaryText)
          }
        } icon: {
          Image(systemName: "waveform.path.ecg")
        }
      }
      Toggle(isOn: $bigDays) {
        Label {
          VStack(alignment: .leading, spacing: 2) {
            Text("Big portfolio days")
            Text("When your whole portfolio moves 3% or more in a day.")
              .font(.caption)
              .foregroundStyle(Palette.secondaryText)
          }
        } icon: {
          Image(systemName: "chart.line.uptrend.xyaxis")
        }
      }
      Toggle(isOn: $dividendNotices) {
        Label {
          VStack(alignment: .leading, spacing: 2) {
            Text("Dividends")
            Text("The day before a stock you own goes ex-dividend, the day it pays, and when it raises its dividend.")
              .font(.caption)
              .foregroundStyle(Palette.secondaryText)
          }
        } icon: {
          Image(systemName: "leaf.fill")
        }
      }
      Toggle(isOn: $weeklyReport) {
        Label {
          VStack(alignment: .leading, spacing: 2) {
            Text("Your week")
            Text("After Friday's close: your week against the S&P 500, your best and worst stock, and the plan closest to happening.")
              .font(.caption)
              .foregroundStyle(Palette.secondaryText)
          }
        } icon: {
          Image(systemName: "calendar.badge.checkmark")
        }
      }
      Toggle(isOn: $quietAlerts) {
        Label("Deliver quietly", systemImage: "moon")
      }
      if subscription.isPro && headsUpEnabled {
        Picker("Warn me within", selection: $headsUpThreshold) {
          Text("2%").tag(0.02)
          Text("3%").tag(0.03)
          Text("5%").tag(0.05)
        }
      }
    } header: {
      Text("Alerts")
    } footer: {
      #if os(macOS)
      Text(notificationStatus == .denied
           ? "Notifications are off, so Owlfolio can't tell you when a target is reached."
           : "Owlfolio checks prices every few minutes while it's running, even with the window closed, as long as it's in the menu bar. Quiet delivery won't break through Focus.")
      #else
      Text(notificationStatus == .denied
           ? "Notifications are off, so Owlfolio can't tell you when a target is reached."
           : "Owlfolio checks prices in the background several times an hour. iOS decides the exact timing. Quiet delivery won't break through Focus.")
      #endif
    }
  }

  private var briefTime: Binding<Date> {
    Binding {
      Calendar.current.date(bySettingHour: briefMinutes / 60, minute: briefMinutes % 60, second: 0, of: .now) ?? .now
    } set: { date in
      let components = Calendar.current.dateComponents([.hour, .minute], from: date)
      briefMinutes = (components.hour ?? 8) * 60 + (components.minute ?? 30)
    }
  }

  private var briefSection: some View {
    Section {
      Toggle(isOn: $showsBrief) {
        Label("Show Daily Brief", systemImage: "flame")
      }
      if showsBrief {
        Toggle(isOn: $briefReminder) {
          Label("Reminder", systemImage: "bell")
        }
        if briefReminder {
          DatePicker("Time", selection: briefTime, displayedComponents: .hourAndMinute)
        }
      }
    } header: {
      Text("Daily Brief")
    } footer: {
      Text(showsBrief ? "A one-minute check-in that keeps your streak alive. You're on a \(progress.streak)-day streak." : "The brief and streak are hidden. Turn them back on any time.")
    }
    .onChange(of: briefReminder) { reschedule() }
    .onChange(of: showsBrief) { reschedule() }
    .onChange(of: briefMinutes) { reschedule() }
  }

  private func reschedule() {
    Task { await NotificationManager.scheduleBriefReminders(streak: progress.streak, skipToday: progress.isBriefDoneToday) }
  }

  private var portfolioSection: some View {
    Section {
      Picker("Currency", selection: $baseCurrency) {
        ForEach(AlertSettings.supportedCurrencies, id: \.self) { code in
          Text("\(code) · \(Locale.current.localizedString(forCurrencyCode: code) ?? code)").tag(code)
        }
      }
      .onChange(of: baseCurrency) { _, code in
        Task { await quotes.setBaseCurrency(code) }
      }
      LabeledContent("Cash for buying dips") {
        // No cash yet is an empty field, so typing starts fresh instead of after "0,00 €".
        TextField("0", value: Binding { cash > 0 ? cash : nil } set: { cash = max($0 ?? 0, 0) }, format: .currency(code: baseCurrency))
          .keyboardType(.decimalPad)
          .keyboardDoneButton()
          .labelsHidden()
          .multilineTextAlignment(.trailing)
      }
      Button("Import from Broker", systemImage: "tray.and.arrow.down") { showsImport = true }
    } header: {
      Text("Portfolio")
    } footer: {
      Text("Totals and dividends are converted into this currency using live exchange rates.")
    }
  }

  private var flockSection: some View {
    Section {
      Toggle(isOn: $shareWithFlock) {
        Label("Share anonymously with the flock", systemImage: "person.3")
      }
      .onChange(of: shareWithFlock) { _, isOn in
        if !isOn {
          withdrawAllFromFlock()
          Task { await flock.withdrawPortfolio() }
        }
      }
    } header: {
      Text("The Flock")
    } footer: {
      Text("Shares your alert levels and what percentage each stock is of your portfolio, never your name or amounts.")
    }
  }

  private var appearanceSection: some View {
    Section("Appearance") {
      Picker("Language", selection: $language) {
        Text("System").tag("")
        ForEach(AppLanguage.all, id: \.code) { Text(verbatim: $0.name).tag($0.code) }
      }
      .onChange(of: language) { _, code in
        AppLanguage.apply(code)
        showsLanguageNote = true
      }
      Text("A new language takes effect after you close Owlfolio completely and open it again.")
        .font(.footnote)
        .foregroundStyle(Palette.secondaryText)
      Picker("Theme", selection: $appearance) {
        ForEach(AppearanceMode.allCases) { mode in
          Label(mode.title, systemImage: mode.systemImage).tag(mode)
        }
      }
      .pickerStyle(.inline)
      .labelsHidden()
    }
  }

  /// Siri and Shortcuts, so people find them: Apple's own tip, and the Shortcuts app on iPhone and iPad.
  private var siriSection: some View {
    Section {
      Button {
        router.showsAskDippy = true
      } label: {
        Label("Chat with Dippy", systemImage: "bubble.left.and.text.bubble.right")
      }
      NavigationLink {
        SiriPhrasesView()
      } label: {
        HStack {
          Label("What to Say to Siri", systemImage: "waveform")
          Spacer()
          DisclosureChevron()
        }
      }
      #if os(iOS)
      ShortcutsLink()
        .shortcutsLinkStyle(.automaticOutline)
        .frame(maxWidth: .infinity)
      #endif
    } header: {
      Text("Dippy, Siri & Shortcuts")
    } footer: {
      Text("Works without opening Owlfolio, on your iPhone, iPad, Mac and in CarPlay.")
    }
  }

  /// GDPR: see and take everything Dipwise stores, or delete all of it.
  private var yourDataSection: some View {
    Section {
      if let export = exportURL {
        ShareLink(item: export) {
          Label("Export My Data", systemImage: "square.and.arrow.up")
        }
      } else {
        Button("Prepare My Data", systemImage: "doc.text") { exportURL = UserData.export(from: modelContext) }
      }
      Button("Delete All My Data", systemImage: "trash", role: .destructive) { showsDeleteAll = true }
        // The Mac draws a destructive row in plain text; red says what it does everywhere.
        .foregroundStyle(.red)
    } header: {
      Text("Your Data")
    } footer: {
      Text(DataStore.shared.isICloudAvailable
           ? "Your stocks, alerts, settings and progress sync through your iCloud to every device with your Apple Account, and come back if you reinstall Owlfolio. Deleting removes them everywhere, withdraws what you shared with the Flock and resets Owlfolio. Purchases stay with your Apple Account."
           : "iCloud is off on this device, so your stocks and alerts are kept here only. Turn on iCloud in Settings to keep them safe and on all your devices. Deleting removes everything and resets Owlfolio. Purchases stay with your Apple Account.")
    }
    // A centered alert that dims everything else: the clearest way to ask before something that can't be undone.
    .alert("Delete all your data?", isPresented: $showsDeleteAll) {
      Button("Cancel", role: .cancel) {}
      Button("Delete Everything", role: .destructive) {
        UserData.deleteEverything(in: modelContext, flock: flock)
      }
    } message: {
      Text("This can't be undone.")
    }
  }

  private var supportSection: some View {
    Section("Support") {
      Button("Rate Owlfolio", systemImage: "star") { requestReview() }
      if let mail = URL(string: "mailto:\(AppLinks.supportEmail)?subject=Owlfolio%20\(appVersion)") {
        Link(destination: mail) {
          Label("Contact Support", systemImage: "envelope")
        }
      }
      ShareLink(item: "Owlfolio watches your stocks and tells you when they hit your price. Check it out on the App Store.") {
        Label("Tell a Friend", systemImage: "square.and.arrow.up")
      }
    }
  }

  /// The first row of Settings: who you are, or an invitation to sign in.
  private var profileSection: some View {
    Section {
      NavigationLink {
        ProfileView()
      } label: {
        HStack(spacing: 14) {
          ProfileAvatar(size: 56)
          VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
              Text("Your Profile")
                .font(.headline)
              if subscription.isPro { ProBadge() }
            }
            Text(AccountStore.shared.account?.email ?? String(localized: "Sign in, your progress, and your plan"))
              .font(.subheadline)
              .foregroundStyle(Palette.secondaryText)
              .lineLimit(3)
          }
          Spacer(minLength: 0)
          DisclosureChevron()
        }
        .padding(.vertical, 4)
        // The whole card opens the profile, not just its text.
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
      }
    }
  }

  private var aboutSection: some View {
    Section {
      NavigationLink {
        PrivacyPolicyView()
      } label: {
        HStack {
          Label("Privacy Policy", systemImage: "hand.raised")
          Spacer()
          DisclosureChevron()
        }
      }
      Link(destination: AppLinks.termsOfUse) {
        Label("Terms of Use", systemImage: "doc.text")
      }
      LabeledContent("Version", value: appVersion)
    } header: {
      Text("About")
    } footer: {
      Text("Owlfolio is not a broker, does not execute trades, and does not provide investment advice. Market data may be delayed and is provided for information only.")
    }
  }

  #if DEBUG
  private var developerSection: some View {
    @Bindable var subscription = subscription
    return Section {
      Toggle("Showcase Mode", isOn: Binding(get: { DemoPortfolio.isShowcase }, set: { isOn in
        UserDefaults.standard.set(isOn, forKey: DemoPortfolio.showcaseKey)
        if isOn { subscription.previewPro = true }
        showsShowcaseRestart = true
      }))
      .alert("Reopen Owlfolio", isPresented: $showsShowcaseRestart) {
        Button("Quit Now") { exit(0) }
        Button("Later", role: .cancel) {}
      } message: {
        Text("Showcase Mode switches the next time Owlfolio opens.")
      }
      Toggle("Preview Pro Features", isOn: $subscription.previewPro)
      Button("Send Test Notification") {
        Task {
          await NotificationManager.requestAuthorization()
          await NotificationManager.sendTest()
        }
      }
      Button("Show Onboarding Again") { hasCompletedOnboarding = false }
      // Development only: lets the daily brief, its flock check-in and this week's votes be done again right away,
      // as many times a day as testing needs.
      Button("Reset Today's Brief and Flock Check-In") {
        progress.resetTodayForTesting()
        DeveloperReset.briefAndFlock()
      }
    } header: {
      Text("Developer")
    } footer: {
      Text("Showcase Mode fills every screen with a demo portfolio, transactions, alerts and a busy Flock, with Pro on. It uses its own storage; your portfolio is untouched and returns when you turn it off.")
    }
  }
  #endif

  private func withdrawAllFromFlock() {
    let alerts = (try? modelContext.fetch(FetchDescriptor<PriceAlert>())) ?? []
    Task {
      for alert in alerts { await flock.withdraw(alert) }
      try? modelContext.save()
    }
  }
}

#if DEBUG
/// Development only: undoes today's brief, flock check-in and this week's votes, so they can be tested again.
enum DeveloperReset {
  @MainActor
  static func briefAndFlock() {
    let defaults = UserDefaults.standard
    defaults.removeObject(forKey: "flock.checkIn")
    let today = FlockCalendar.dayKey()
    if let data = defaults.data(forKey: "flock.checkInHistory"),
       let history = try? JSONDecoder().decode([FlockCheckIn].self, from: data) {
      defaults.set(try? JSONEncoder().encode(history.filter { $0.day != today }), forKey: "flock.checkInHistory")
    }
    let week = FlockCalendar.weekKey()
    for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("vote-") && key.hasSuffix("-\(week)") {
      defaults.removeObject(forKey: key)
    }
    ToastCenter.shared.show("Brief and flock check-in reset", systemImage: "arrow.counterclockwise")
  }
}
#endif
