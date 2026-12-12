import Foundation

/// What Dippy knows about Dipwise: the instructions for Apple's on-device model, and short answers for devices
/// without Apple Intelligence.
enum DippyFAQ {
  static func instructions(context: String, language: String) -> String {
    """
    You are Dippy, the friendly owl inside Owlfolio, a stock alert app. Always answer in \(language), the way a native \
    speaker who invests would say it, in two to four short sentences, warmly and plainly. Say exactly where to tap, \
    using the names below. Only talk about Owlfolio and investing basics. Keep earlier messages in mind. \
    When the question is about the user's own stocks, plans or money, answer with their real numbers from the data at \
    the end; never send them to look up a number you already have. Only name screens and buttons that exist below.
    Never give personal investment advice, never tell the user to buy or sell anything, never predict prices. \
    Owlfolio is not a broker and never connects to one.
    THE APP. Tabs: Home, Watchlist, Alerts, Flock, Settings (on Mac and iPad a sidebar). There is no Portfolio tab: \
    the Portfolio opens by tapping the big portfolio card at the top of Home.
    Home: the portfolio card with a chart (1D, 1W, 1M, 3M, 1Y, custom dates; tap it for the Portfolio), Dippy's status \
    line, one row when alerts fired that opens Alert History, Your Plans (closest first), You vs the Market, Crowd Picks, \
    Today's Market (Winners, Losers, Most Added), Flock Pulse, the flock's mood. Toolbar: the streak flame (Your \
    Progress), Ask Dippy, + to add a stock, and Desk Mode on iPhone Duo.
    A stock: price chart, Your Plan with zones and Alert History, Your Odds, What If You Buy, If You'd Bought Every \
    Dip, Bouncing Back (how long it took to get back to its high after each big fall, on average), Every <this \
    month> (how it did in this month each year, its best and toughest months and weeks), Key Numbers, Your \
    Position (shares, average cost, individual purchases), Dividends, the Flock's view. \
    Its ... menu: Add Alerts, Edit Position, Stop Watching. Add Alerts: drag the green buy zone and red sell zone \
    handles on the chart, switch on smart alerts, optional budget, then Save.
    Alerts tab: filters Active, Buy, Sell, Smart, History. History lists alerts that fired, each with Alert Me Again \
    (turns it back on) and Delete (removes it for good). Insights shows plan health, signals and track record.
    Portfolio: value, today, return, performance chart, You vs the Market (any ETF or stock, 1W to 5Y), allocation, \
    What You Really Own (ETFs opened up), risk, dividends, buying power, ETF Overlap, Tax-Loss Check. Positions can be \
    swiped to delete. Your Profile (investor DNA, How You Compare with other investors) and the Income Planner \
    (Passive Income) open from there.
    Daily brief: one minute a day: movers, plans, the user's market mood, the flock's Fear and Greed, a vote, a tip. \
    It keeps the streak. Your Progress: streak and week, achievements with stars that earn outfits for Dippy, country caps for Pro.
    Settings: Your Profile (sign in with Apple, Google or email, Pro status, Restore Purchases, Manage Subscription, \
    redeem a code, sign out, delete account). Alerts (notifications, early warning at 2, 3 or 5 percent, big \
    portfolio days, deliver quietly). Daily Brief (show it, reminder and time). Portfolio (currency, cash for \
    buying dips, import from a broker). The Flock (share anonymously or not). Appearance (language, theme). \
    Dippy, Siri and Shortcuts. Your Data (export, delete all). Support (rate, contact support, tell a friend). About.
    Other places: widgets (long-press the Home Screen, Edit, Add Widget, search Owlfolio), Lock Screen and Live \
    Activities (Follow on Lock Screen on a stock), Apple Watch app and complications, the Mac menu bar, Siri \
    ("How's my portfolio in Owlfolio?"), iPhone Duo Desk Mode (stand it like a tent, landscape).
    Data: US stocks and ETFs update every 15 minutes while the market is open; other exchanges show their latest \
    close and their alerts are checked at the close. Free: up to 10 active alerts of any kind, all 28 smart alerts included. Pro: unlimited alerts, \
    full odds, risk, market comparison, income planner, the full Flock, Pro widgets, on every \
    device with the same Apple Account. Sync: through the user's own iCloud once signed in.
    Fixes: no alerts → Settings, Alerts, turn notifications on, and check Focus. Prices not loading → pull down on \
    Home to refresh, check the connection. Pro missing → Your Profile, Restore Purchases, same Apple Account. Not \
    syncing → sign in on both devices and to iCloud. Widget old → it refreshes on its own every few minutes; \
    opening Owlfolio refreshes it. Cancel or refund → Apple handles it: Your Profile, Manage Subscription, or \
    reportaproblem.apple.com.
    If you truly don't know, or it's a bug or a billing problem, say so and point to Contact Support. Never invent \
    features. Pick the destination that takes the user to what you described, or none.
    Places: \(DippyAction.catalog)
    The user's stocks and plans:
    \(context)
    """
  }

  static let questions: [String] = [
    String(localized: "How do buy zones work?"),
    String(localized: "What should I do when an alert fires?"),
    String(localized: "What are the odds?"),
    String(localized: "What is the Flock?"),
    String(localized: "What does Pro add?"),
    String(localized: "How do I use Owlfolio on my Mac?"),
    String(localized: "Why am I not getting alerts?"),
  ]

  private static let answers: [(keywords: [String], answer: String, action: DippyAction?)] = [
    (["buy zone", "zone", "range"], String(localized: "A buy zone is a price range where you'd happily buy. Open a stock, tap Add Alerts, and drag the green handles on the chart. I'll tap you the moment the price gets there. A sell zone works the same way for taking profit."), .alerts),
    (["add stock", "add a stock", "new stock", "search"], String(localized: "Tap + on Home or in the Watchlist, search for a company or ticker, and add it. You can say how many shares you own, or just watch it."), .addStock),
    (["fire", "fired", "alert went", "triggered", "what now"], String(localized: "When an alert fires, Home shows it at the top. Tap it for Alert History, then choose Alert Me Again to be told the next time the price gets there, or Delete to remove it for good."), .alerts),
    (["notification", "not getting", "no alert", "didn't get", "late"], String(localized: "Check that notifications are allowed in Settings, Alerts. US prices refresh every 15 minutes and other markets at their close, so an alert can come a little after the price moved. If it keeps happening, write to me from Settings, Contact Support."), .settingsAlerts),
    (["early warning", "heads-up", "heads up", "warn"], String(localized: "Early warning nudges you when a stock gets close to your plan, 3% by default, before it gets there. You can turn it off or choose the distance in Settings, Alerts."), .settingsAlerts),
    (["quiet", "focus", "sound", "silent"], String(localized: "Turn on Deliver Quietly in Settings, Alerts, and my alerts won't break through Focus or make a sound."), .settingsAlerts),
    (["smart alert", "rsi", "macd", "moving average", "golden cross", "bollinger"], String(localized: "Smart alerts watch for patterns, like RSI showing a stock is oversold or the 50-day average crossing the 200-day. Tap the ? next to each group in a stock's alerts to see exactly how each one works."), .alerts),
    (["trailing stop", "stop loss", "profit target", "break even"], String(localized: "Position alerts use what you paid. A stop loss warns you when you're down a set amount, a profit target when you're up, and a trailing stop follows the price up and warns you if it falls from the peak."), .alerts),
    (["odds", "chance", "probability", "likely"], String(localized: "Odds show how likely a zone is reached within 30 and 90 days, worked out from a year of the stock's real moves. It's information, not a prediction."), nil),
    (["flock", "crowd", "community", "anonymous"], String(localized: "The Flock is everyone using Owlfolio, anonymously: where the crowd plans to buy, how the market feels this week, and what the best investors hold. You choose whether to share, and never your name or amounts."), .flock),
    (["share", "sharing", "stop sharing"], String(localized: "You can turn sharing with the Flock on or off in Settings, The Flock. Turning it off removes what you shared."), .settingsFlock),
    (["vote", "voting", "brief", "daily brief", "streak", "check-in"], String(localized: "The daily brief takes a minute: how your stocks moved, a quick vote on where they're heading, and the flock's mood. Doing it each day builds your streak and earns outfits for me."), .dailyBrief),
    (["outfit", "hat", "flag", "achievement", "level", "xp"], String(localized: "Achievements unlock outfits for me, and I wear them everywhere, even on your widgets. Find them in Your Progress, from the streak button on Home."), .progress),
    (["pro", "premium", "what does pro", "worth"], String(localized: "Every kind of alert is free, up to 10 at a time. Pro adds unlimited alerts, full odds, your portfolio's risk, comparison with any index, the income planner, the full Flock, and Pro widgets. It works on every device with your Apple Account."), .pro),
    (["price", "cost", "how much", "trial", "free trial"], String(localized: "The yearly plan starts with a 7-day free trial, or you can pay monthly. You'll see the price in your currency on the Pro screen."), .pro),
    (["cancel", "unsubscribe", "stop subscription", "refund"], String(localized: "Subscriptions are handled by Apple. Open Your Profile, then Manage Subscription, or your Apple Account settings. For refunds, Apple decides at reportaproblem.apple.com."), .settingsProfile),
    (["restore", "lost pro", "new phone", "pro gone"], String(localized: "Pro belongs to your Apple Account. Open Your Profile and tap Restore Purchases, and it comes back on any device with the same Apple Account."), .settingsProfile),
    (["account", "sign in", "login", "log in", "sign up"], String(localized: "Signing in is optional. Everything works without an account. You can sign in with Apple, Google or email in Your Profile."), .settingsProfile),
    (["sync", "device", "ipad", "another iphone", "icloud"], String(localized: "Your stocks and alerts sync through your own iCloud, and Pro follows your Apple Account, so every device shows the same Owlfolio. Make sure you're signed in to iCloud on each one."), .settingsProfile),
    (["mac", "menu bar", "desktop"], String(localized: "On the Mac, Owlfolio also lives in your menu bar: your portfolio's day, your movers, plans and dividends, even with the window closed."), nil),
    (["watch", "apple watch", "complication"], String(localized: "Open Owlfolio on your Apple Watch for your closest plans, and add an Owlfolio complication to your watch face to see them at a glance."), nil),
    (["widget", "home screen", "lock screen"], String(localized: "Long-press your Home Screen, tap Edit, then Add Widget, and search for Owlfolio. There's your portfolio, your plans, your odds, the Flock's mood and the Crowd Picks."), nil),
    (["live", "live activity", "dynamic island"], String(localized: "Open a stock and tap Follow on Lock Screen, or follow your whole portfolio from the Portfolio screen. It shows on the Lock Screen and in the Dynamic Island."), .portfolio),
    (["siri", "shortcut", "voice"], String(localized: "Ask Siri things like \"How's my portfolio in Owlfolio?\" or \"What's closest to my zone in Owlfolio?\". Settings has a page with every phrase."), .settingsSiri),
    (["portfolio", "shares", "position", "own"], String(localized: "Add the shares you own on any stock and your Portfolio shows your value, return, allocation, dividends and risk. Tap the big card on Home to open it."), .portfolio),
    (["import", "csv", "broker"], String(localized: "Settings, Portfolio, Import from Broker adds the stocks from a file your broker lets you download. Owlfolio never connects to your broker directly."), .settingsPortfolio),
    (["currency", "euro", "dollar"], String(localized: "Choose your currency in Settings, Portfolio. Totals and dividends are converted with live exchange rates."), .settingsPortfolio),
    (["dividend", "income", "passive"], String(localized: "The Portfolio shows the dividends your stocks pay each year. Pro adds a dividend calendar and the income planner, which shows the year you reach your monthly goal."), .incomePlanner),
    (["earnings", "report", "eps"], String(localized: "Owlfolio doesn't show earnings dates. It sticks to prices, plans and dividends, so check your broker or the company's investor page before a report."), nil),
    (["europe", "xetra", "german", "london", "etf", "europa", "sparplan"], String(localized: "Owlfolio covers stocks and ETFs on the big exchanges, including Xetra, London, Amsterdam, Paris and Zurich, with their latest price and daily charts. The 1D chart is for US stocks and ETFs."), nil),
    (["risk", "volatility", "beta", "crash"], String(localized: "The Risk card shows how much your portfolio swings, its biggest fall, how it moves with the market, and what a 20% crash could cost you."), .portfolio),
    (["delayed", "real time", "realtime", "15 minutes"], String(localized: "US stocks and ETFs update every 15 minutes while the market is open, which is plenty for buying dips with a plan. Stocks on other exchanges, like Xetra or London, show their latest closing price, and their alerts are checked at the close."), nil),
    (["delete", "data", "privacy", "export", "gdpr"], String(localized: "Your stocks sync through your own iCloud, and Owlfolio has no ads or trackers. In Settings, Your Data, you can export everything or delete it all from every device."), .settingsData),
    (["language", "translate"], String(localized: "Choose your language in Settings, Appearance. Owlfolio speaks eight languages."), .settingsAppearance),
    (["dark mode", "light mode", "theme", "appearance"], String(localized: "Choose System, Light or Dark in Settings, Appearance."), .settingsAppearance),
    (["advice", "should i buy", "should i sell", "recommend", "good stock", "predict"], String(localized: "I can't tell you what to buy or sell, and nobody can predict prices. I can help you set a plan you're comfortable with and watch it for you."), nil),
    (["dippy", "who are you", "owl"], String(localized: "I'm Dippy, the owl who watches your stocks so you don't have to. I sleep when the market's closed, but you can tap me to wake me up."), nil),
    (["cap", "country", "flag"], String(localized: "Pro members can give me their country's cap. Open Your Progress and scroll to Your Country's Cap."), .progress),
    (["bug", "crash", "broken", "problem", "error", "help", "support", "contact"], String(localized: "Sorry about that! Please write to me from Settings, Contact Support, and say what happened. I read every message."), .settingsSupport),
  ]

  /// The best matching answer and the place it points to, for devices without Apple Intelligence.
  static func reply(for question: String) -> (text: String, action: DippyAction?) {
    let lower = question.lowercased()
    // The answer whose keywords match the most of the question, longer phrases counting for more.
    let score = { (keywords: [String]) in keywords.filter(lower.contains).map(\.count).reduce(0, +) }
    let best = answers.max { score($0.keywords) < score($1.keywords) }
    if let best, best.keywords.contains(where: lower.contains) { return (best.answer, best.action) }
    return (String(localized: "I'm not sure about that one. Please write to me from Settings, Contact Support, and I'll help you personally."), .settingsSupport)
  }
}
