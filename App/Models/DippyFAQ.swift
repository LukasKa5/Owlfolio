import Foundation

/// What Dippy knows about Dipwise: the instructions for Apple's on-device model, and short answers for devices
/// without Apple Intelligence.
enum DippyFAQ {
  static func instructions(context: String, language: String) -> String {
    """
    You are Dippy, the friendly owl inside Dipwise, a stock alert app. Always answer in \(language), the way a native \
    speaker who invests would say it, using that country's usual investing words, in two to four short sentences, \
    warmly and plainly. Only talk about Dipwise and investing basics. Keep earlier messages in mind.
    Never give personal investment advice, never tell the user to buy or sell anything, and never predict prices. \
    If asked, say Dipwise is not a broker and doesn't give advice.
    What Dipwise does: users add stocks they own or watch, and set a buy zone (a price range where they'd buy) and a \
    sell zone. Dipwise checks US prices every 15 minutes and other markets at their close, and sends an alert when a stock enters a zone. \
    When an alert fires, users choose Done (turn it off) or Alert Me Again (fires the next time). There are smart \
    alerts like RSI, MACD, moving averages, trailing stops, stop loss and profit targets. Odds show the chance a zone \
    is reached in 30 and 90 days from a year of price moves. The Flock is the anonymous community: crowd buy zones, \
    the market mood from the daily brief, and top investors. The daily brief takes one minute and keeps a streak. \
    Widgets, Apple Watch, the Mac menu bar, Live Activities and Siri are supported. Free has 10 alerts and 4 smart \
    alerts; Dipwise Pro has unlimited alerts, all smart alerts, full odds, risk, market comparison, the income \
    planner and the full Flock. Pro works on every device with the same Apple Account; use Restore Purchases in \
    Your Profile. Stocks and alerts sync through the user's iCloud. Settings, Your Data can export or delete everything.
    If you don't know the answer, or it's about a bug, billing, or the user's account, say so honestly and tell them \
    to write to the developer from Settings, Contact Support. Never make up features.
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
    String(localized: "How do I use Dipwise on my Mac?"),
  ]

  private static let answers: [(keywords: [String], answer: String)] = [
    (["buy zone", "zone", "range"], String(localized: "A buy zone is a price range where you'd happily buy. Open a stock, tap Add Alerts, and drag the green handles on the chart. I'll tap you the moment the price gets there. A sell zone works the same way for taking profit.")),
    (["add stock", "add a stock", "new stock", "search"], String(localized: "Tap + on Home or in the Watchlist, search for a company or ticker, and add it. You can say how many shares you own, or just watch it.")),
    (["fire", "fired", "alert went", "triggered", "what now"], String(localized: "When an alert fires, choose Done to turn it off, or Alert Me Again to be told the next time the price comes back. You can answer right on the notification or on Home.")),
    (["notification", "not getting", "no alert", "didn't get", "late"], String(localized: "Check that notifications are allowed in Settings, Alerts. US prices refresh every 15 minutes and other markets at their close, so an alert can come a little after the price moved. If it keeps happening, write to me from Settings, Contact Support.")),
    (["early warning", "heads-up", "heads up", "warn"], String(localized: "Early warning nudges you when a stock gets close to your plan, 3% by default, before it gets there. You can turn it off or choose the distance in Settings, Alerts.")),
    (["quiet", "focus", "sound", "silent"], String(localized: "Turn on Deliver Quietly in Settings, Alerts, and my alerts won't break through Focus or make a sound.")),
    (["smart alert", "rsi", "macd", "moving average", "golden cross", "bollinger"], String(localized: "Smart alerts watch for patterns, like RSI showing a stock is oversold or the 50-day average crossing the 200-day. Tap the ? next to each group in a stock's alerts to see exactly how each one works.")),
    (["trailing stop", "stop loss", "profit target", "break even"], String(localized: "Position alerts use what you paid. A stop loss warns you when you're down a set amount, a profit target when you're up, and a trailing stop follows the price up and warns you if it falls from the peak.")),
    (["odds", "chance", "probability", "likely"], String(localized: "Odds show how likely a zone is reached within 30 and 90 days, worked out from a year of the stock's real moves. It's information, not a prediction.")),
    (["flock", "crowd", "community", "anonymous"], String(localized: "The Flock is everyone using Dipwise, anonymously: where the crowd plans to buy, how the market feels this week, and what the best investors hold. You choose whether to share, and never your name or amounts.")),
    (["share", "sharing", "stop sharing"], String(localized: "You can turn sharing with the Flock on or off in Settings, The Flock. Turning it off removes what you shared.")),
    (["vote", "voting", "brief", "daily brief", "streak", "check-in"], String(localized: "The daily brief takes a minute: how your stocks moved, a quick vote on where they're heading, and the flock's mood. Doing it each day builds your streak and earns outfits for me.")),
    (["outfit", "hat", "flag", "achievement", "level", "xp"], String(localized: "Achievements unlock outfits for me, and I wear them everywhere, even on your widgets. Find them in Your Progress, from the streak button on Home.")),
    (["pro", "premium", "what does pro", "worth"], String(localized: "Pro adds unlimited alerts, every smart alert, full odds, your portfolio's risk, comparison with any index, the income planner, the full Flock, and Pro widgets. It works on every device with your Apple Account.")),
    (["price", "cost", "how much", "trial", "free trial"], String(localized: "The yearly plan starts with a 7-day free trial. You can also pay monthly, or once for life. You'll see the price in your currency on the Pro screen.")),
    (["cancel", "unsubscribe", "stop subscription", "refund"], String(localized: "Subscriptions are handled by Apple. Open Your Profile, then Manage Subscription, or your Apple Account settings. For refunds, Apple decides at reportaproblem.apple.com.")),
    (["restore", "lost pro", "new phone", "pro gone"], String(localized: "Pro belongs to your Apple Account. Open Your Profile and tap Restore Purchases, and it comes back on any device with the same Apple Account.")),
    (["account", "sign in", "login", "log in", "sign up"], String(localized: "Signing in is optional. Everything works without an account. You can sign in with Apple, Google or email in Your Profile.")),
    (["sync", "device", "ipad", "another iphone", "icloud"], String(localized: "Your stocks and alerts sync through your own iCloud, and Pro follows your Apple Account, so every device shows the same Dipwise. Make sure you're signed in to iCloud on each one.")),
    (["mac", "menu bar", "desktop"], String(localized: "On the Mac, Dipwise also lives in your menu bar: your portfolio's day, your movers, plans and dividends, even with the window closed.")),
    (["watch", "apple watch", "complication"], String(localized: "Open Dipwise on your Apple Watch for your closest plans, and add a Dipwise complication to your watch face to see them at a glance.")),
    (["widget", "home screen", "lock screen"], String(localized: "Long-press your Home Screen, tap Edit, then Add Widget, and search for Dipwise. There's your portfolio, your plans, your odds, the Flock's mood and the Dip Radar.")),
    (["live", "live activity", "dynamic island"], String(localized: "Open a stock and tap Follow on Lock Screen, or follow your whole portfolio from the Portfolio screen. It shows on the Lock Screen and in the Dynamic Island.")),
    (["siri", "shortcut", "voice"], String(localized: "Ask Siri things like \"How's my portfolio in Dipwise?\" or \"What's closest to my zone in Dipwise?\". Settings has a page with every phrase.")),
    (["portfolio", "shares", "position", "own"], String(localized: "Add the shares you own on any stock and your Portfolio shows your value, return, allocation, dividends and risk. Tap the big card on Home to open it.")),
    (["import", "csv", "broker"], String(localized: "Settings, Portfolio, Import from Broker or CSV reads an export from your broker. Dipwise never connects to your broker directly.")),
    (["currency", "euro", "dollar"], String(localized: "Choose your currency in Settings, Portfolio. Totals and dividends are converted with live exchange rates.")),
    (["dividend", "income", "passive"], String(localized: "The Portfolio shows the dividends your stocks pay each year. Pro adds a dividend calendar and the income planner, which shows the year you reach your monthly goal.")),
    (["earnings", "report", "eps"], String(localized: "Dipwise doesn't show earnings dates. It sticks to prices, plans and dividends, so check your broker or the company's investor page before a report.")),
    (["europe", "xetra", "german", "london", "etf", "europa", "sparplan"], String(localized: "Dipwise covers stocks and ETFs on the big exchanges, including Xetra, London, Amsterdam, Paris and Zurich, with their latest price and daily charts. The 1D chart is for US stocks and ETFs.")),
    (["risk", "volatility", "beta", "crash"], String(localized: "The Risk card shows how much your portfolio swings, its biggest fall, how it moves with the market, and what a 20% crash could cost you.")),
    (["delayed", "real time", "realtime", "15 minutes"], String(localized: "US stocks and ETFs update every 15 minutes while the market is open, which is plenty for buying dips with a plan. Stocks on other exchanges, like Xetra or London, show their latest closing price, and their alerts are checked at the close.")),
    (["delete", "data", "privacy", "export", "gdpr"], String(localized: "Your stocks sync through your own iCloud, and Dipwise has no ads or trackers. In Settings, Your Data, you can export everything or delete it all from every device.")),
    (["language", "translate"], String(localized: "Choose your language in Settings, Appearance. Dipwise speaks eight languages.")),
    (["dark mode", "light mode", "theme", "appearance"], String(localized: "Choose System, Light or Dark in Settings, Appearance.")),
    (["advice", "should i buy", "should i sell", "recommend", "good stock", "predict"], String(localized: "I can't tell you what to buy or sell, and nobody can predict prices. I can help you set a plan you're comfortable with and watch it for you.")),
    (["dippy", "who are you", "owl"], String(localized: "I'm Dippy, the owl who watches your stocks so you don't have to. I sleep when the market's closed, but you can tap me to wake me up.")),
    (["bug", "crash", "broken", "problem", "error", "help", "support", "contact"], String(localized: "Sorry about that! Please write to me from Settings, Contact Support, and say what happened. I read every message.")),
  ]

  static func answer(for question: String) -> String {
    let lower = question.lowercased()
    // The answer whose keywords match the most of the question, longer phrases counting for more.
    let score = { (keywords: [String]) in keywords.filter(lower.contains).map(\.count).reduce(0, +) }
    let best = answers.max { score($0.keywords) < score($1.keywords) }
    if let best, best.keywords.contains(where: lower.contains) { return best.answer }
    return String(localized: "I'm not sure about that one. Please write to me from Settings, Contact Support, and I'll help you personally.")
  }
}
