import SwiftData
import SwiftUI

/// Every alert on a stock in one place: one buy zone, one sell zone, and any smart alerts.
/// It's the only alert screen, so adding, changing, and following a suggestion all happen here.
struct PlanBuilderView: View {
  var holding: Holding
  /// An alert to start with already picked, such as a signal from Insights or a zone copied from the crowd.
  var suggestion: AlertRule?
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack { Group {
      PlanBuilderForm(holding: holding, isNewStock: false, suggestion: suggestion) { dismiss() }
    }.dipwiseSheetBars() }
  }
}

/// Opens the plan for a stock, optionally with a suggested alert already picked.
struct PlanRequest: Identifiable {
  var holding: Holding
  var suggestion: AlertRule?
  var id: String { "\(holding.symbol)-\(suggestion?.kind.rawValue ?? "plan")" }
}

/// The alerts screen itself. Also the last step of adding a stock, pushed inside that flow.
struct PlanBuilderForm: View {
  var holding: Holding
  /// The stock was just added: the user can skip, and there's no way back to the previous step.
  var isNewStock: Bool
  var suggestion: AlertRule? = nil
  var onFinish: () -> Void

  @Environment(\.modelContext) private var modelContext
  @Environment(QuoteStore.self) private var quotes
  @Environment(FlockService.self) private var flock
  @Environment(SubscriptionManager.self) private var subscription
  @Environment(ProgressStore.self) private var progress
  @State private var draft = PlanDraft()

  /// Every smart alert this stock can use: position alerts only once shares are owned, the Flock's once it's live.
  private var allAvailableKinds: [AlertKind] {
    AlertKind.smart.filter { kind in
      (holding.isOwned || !kind.needsCost) && (kind.category != .crowd || flock.isAvailable)
    }
  }
  @State private var budget: Double?
  @State private var showsPaywall = false
  /// The locked feature whose explainer is showing.
  @State private var tour: LockedFeature?
  /// For a plan the price has already reached: alert right away, instead of the next time it gets there.
  @State private var alertNow = false
  /// Early warnings are off until the user tries them, here, where they make sense.
  @AppStorage(AlertSettings.headsUpEnabledKey) private var headsUpEnabled = false
  @State private var didLoad = false

  private var quote: Quote? { quotes[holding.symbol] }
  private func format(_ value: Double) -> String { quote?.formatted(value) ?? value.formatted() }

  private func round(_ value: Double) -> Double {
    let step: Double = value >= 1000 ? 1 : (value >= 10 ? 0.05 : 0.001)
    return (value / step).rounded() * step
  }

  private var rules: [(rule: AlertRule, budget: Double)] {
    guard let quote else { return [] }
    var draft = draft
    draft.budget = budget ?? 0
    return draft.rules(price: quote.price, cost: holding.averageCost)
  }

  /// New alerts this plan adds (zones replace the existing buy or sell plan).
  private var newAlertCount: Int {
    rules.filter { item in
      switch item.rule.kind.side {
      // A range and one price are the same plan, so switching between them adds nothing.
      case .buy where item.rule.kind.category == .zones: holding.buyZone == nil
      case .sell where item.rule.kind.category == .zones: holding.sellZone == nil
      default: !holding.activeAlerts.contains { $0.kind == item.rule.kind }
      }
    }.count
  }

  private var needsPro: Bool {
    guard !subscription.isPro else { return false }
    return AlertLimits.activeAlertCount(in: modelContext) + newAlertCount > FreeTier.maxActiveAlerts
  }

  var body: some View {
    ScrollViewReader { reader in
    Form {
      Group {
        if isNewStock {
          Section {
            HStack(spacing: 14) {
              // Watching means awake: he never sleeps here, whatever the market's hours.
              OwlMark()
                .frame(width: 48, height: 55)
                .accessibilityHidden(true)
              VStack(alignment: .leading, spacing: 3) {
                Text("Dippy is watching \(holding.symbol)")
                  .font(.headline)
                Text("Now tell him what to look for. Pick a zone, any smart alerts, or skip for now.")
                  .font(.subheadline)
                  .foregroundStyle(Palette.secondaryText)
                  .fixedSize(horizontal: false, vertical: true)
              }
            }
            .padding(.vertical, 4)
          }
        }

        if let quote {
          Section {
            ZoneTrack(
              price: quote.price,
              bands: rules.filter { $0.rule.kind.isZone }.map { ZoneTrack.Band(range: $0.rule.lower...$0.rule.upper, side: $0.rule.kind.side, isCrowd: false) }
                + [flock.reports[holding.symbol]?.buyZone.map { ZoneTrack.Band(range: $0, side: .buy, isCrowd: true) }].compactMap { $0 },
              low: nil,
              high: nil,
              format: format
            )
            .padding(.vertical, 6)
            ZoneLegend(showsCrowd: flock.reports[holding.symbol]?.buyZone != nil)
          } header: {
            Text("Preview").dipwiseSectionTitle()
          }
        }

        if let quote {
          let recommended = PlanDraft.recommendedSmart(isOwned: holding.isOwned, paysDividends: !quote.dividends.isEmpty)
          let isAllOn = draft.buyZone && recommended.allSatisfy { draft.smart.contains($0) }
          // Two shortcuts, each its own tile: Dippy's pick on his navy, and everything at once in amber.
          let every = allAvailableKinds
          let isEveryOn = draft.buyZone && every.allSatisfy { draft.smart.contains($0) }
          Section {
            PlanShortcuts(
              recommendedCount: recommended.count,
              everyCount: every.count,
              isOwned: holding.isOwned,
              isRecommendedOn: isAllOn && !isEveryOn,
              isEveryOn: isEveryOn,
              addRecommended: {
                withAnimation(.snappy) {
                  if isAllOn && !isEveryOn {
                    draft.smart.subtract(recommended)
                  } else {
                    // Dippy's pick on its own: just his set, even if every alert was on.
                    draft.smart.subtract(every)
                    draft.buyZone = true
                    if holding.isOwned { draft.sellZone = true }
                    draft.smart.formUnion(recommended)
                  }
                }
              },
              toggleEvery: {
                withAnimation(.snappy) {
                  if isEveryOn {
                    draft.smart.subtract(every)
                  } else {
                    draft.buyZone = true
                    if holding.isOwned { draft.sellZone = true }
                    draft.smart.formUnion(every)
                  }
                }
              }
            )
            // Room on every side, so the selected tile's outline is never cut by the row; no row behind the tiles,
            // on iPhone or on the Mac, so they sit on the page like every other card.
            .padding(3)
            .listRowSeparator(.hidden)
            .dipwiseBareRow()
          }
        }

        // Every kind of alert is free; only the number of active alerts is limited. Over it, say so plainly here,
        // with the way out, instead of a Save button that suddenly reads Unlock.
        if needsPro {
          let total = AlertLimits.activeAlertCount(in: modelContext) + newAlertCount
          Section {
            HStack(alignment: .top, spacing: 12) {
              Image(systemName: "bell.badge.fill")
                .font(.headline)
                .foregroundStyle(Palette.amberText)
                .frame(width: 36, height: 36)
                .background(Palette.amber.opacity(0.18), in: .circle)
                .accessibilityHidden(true)
              VStack(alignment: .leading, spacing: 6) {
                Text("This plan makes \(total) alerts. The free plan watches \(FreeTier.maxActiveAlerts) at a time.")
                  .font(.subheadline.weight(.semibold))
                  .fixedSize(horizontal: false, vertical: true)
                Text("Turn a few off, or let Dippy watch everything with Pro.")
                  .font(.footnote)
                  .foregroundStyle(Palette.secondaryText)
                  .fixedSize(horizontal: false, vertical: true)
                Button("Unlimited Alerts with Pro") { tour = .alerts }
                  .font(.subheadline.weight(.semibold))
                  .buttonStyle(.borderless)
                  .padding(.top, 2)
              }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .contain)
          }
        }

        // A plan the price has already reached says so where it's set, not in a pop-up.
        if let quote, !reachedNow().isEmpty {
          Section {
            VStack(alignment: .leading, spacing: 10) {
              Label {
                Text(reachedNow().count == 1
                     ? "\(holding.symbol) is already there, at \(quote.formatted(quote.price))."
                     : "\(holding.symbol) is already past \(reachedNow().count) of these, at \(quote.formatted(quote.price)).")
                  .font(.headline)
                  .foregroundStyle(Color.primary)
              } icon: {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.buy)
              }
              Text(alertNow ? "Dippy will alert you as soon as you save." : "Dippy will alert you the next time it moves away and comes back.")
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
              Toggle("Alert me right away", isOn: $alertNow)
                .font(.subheadline.weight(.semibold))
                .tint(Palette.buy)
            }
            .padding(.vertical, 4)
          }
        }

        Section {
          Toggle(isOn: $draft.buyZone.animation(.snappy)) {
            Label("Buy zone", systemImage: "arrow.down.to.line.compact")
              .foregroundStyle(Palette.buy)
          }
          if draft.buyZone, let quote {
            Picker("Buy at", selection: $draft.buyExact.animation(.snappy)) {
              Text("A range").tag(false)
              Text("One price").tag(true)
            }
            .pickerStyle(.segmented)
            ZoneEditorChart(values: quote.recent(64).values, side: .buy, lower: $draft.buyLower,
                            upper: draft.buyExact ? nil : $draft.buyUpper,
                            crowdZone: flock.reports[holding.symbol]?.buyZone, format: format)
              .frame(height: 210)
              .padding(.vertical, 4)
            LabeledContent(draft.buyExact ? "Buy at or below" : "Zone",
                           value: draft.buyExact ? format(draft.buyLower) : "\(format(draft.buyLower)) – \(format(draft.buyUpper))")
              .foregroundStyle(Palette.buy)
            VStack(alignment: .leading, spacing: 6) {
              LabeledContent {
                TextField("Optional", value: Binding { budget } set: { budget = $0.flatMap { $0.isFinite && $0 > 0 ? min($0, 100_000_000) : nil } },
                          format: .currency(code: quote.currency))
                  .keyboardType(.decimalPad)
                  .keyboardDoneButton()
                  .multilineTextAlignment(.trailing)
              } label: {
                Text("Budget")
              }
              // Says plainly what the number means, and turns it into shares at the zone's price as it's typed.
              Group {
                let price = draft.buyExact ? draft.buyLower : (draft.buyLower + draft.buyUpper) / 2
                if let budget, budget > 0, price > 0 {
                  Text("About \((budget / price).formatted(.number.precision(.fractionLength(0...2)))) shares at \(format(price)). Dippy reminds you of this amount when the zone is reached.")
                } else {
                  Text("How much money, in \(quote.currency), you'd invest when the price reaches this zone. Dippy shows how many shares that buys. It's only a plan: nothing is ever bought for you.")
                }
              }
              .font(.footnote)
              .foregroundStyle(Palette.secondaryText)
              .fixedSize(horizontal: false, vertical: true)
            }
          }
        } header: {
          HStack {
            Text("Buy")
            Spacer()
            InfoButton(topic: .zones)
          }
        } footer: {
          Text(draft.buyExact ? "Drag the green handle to the price you'd buy at. A range catches more dips, since nobody hits the exact bottom."
                              : "Drag the green handles to the range where you'd happily buy.")
        }

        Section {
          Toggle(isOn: $draft.sellZone.animation(.snappy)) {
            Label("Sell zone", systemImage: "arrow.up.to.line.compact")
              .foregroundStyle(Palette.sell)
          }
          if draft.sellZone, let quote {
            Picker("Sell at", selection: $draft.sellExact.animation(.snappy)) {
              Text("A range").tag(false)
              Text("One price").tag(true)
            }
            .pickerStyle(.segmented)
            ZoneEditorChart(values: quote.recent(64).values, side: .sell, lower: $draft.sellLower,
                            upper: draft.sellExact ? nil : $draft.sellUpper,
                            crowdZone: flock.reports[holding.symbol]?.sellZone, format: format)
              .frame(height: 210)
              .padding(.vertical, 4)
            LabeledContent(draft.sellExact ? "Sell at or above" : "Zone",
                           value: draft.sellExact ? format(draft.sellLower) : "\(format(draft.sellLower)) – \(format(draft.sellUpper))")
              .foregroundStyle(Palette.sell)
          }
        } header: {
          Text("Sell").dipwiseSectionTitle()
        } footer: {
          Text(draft.sellExact ? "Drag the red handle to the price you'd sell at." : "Drag the red handles to where you'd take profit.")
        }
        .id("sellSection")

        Section {
          Toggle(isOn: Binding(get: { headsUpEnabled }, set: { on in
            if on && !subscription.isPro { tour = .headsUp } else { headsUpEnabled = on }
          })) {
            VStack(alignment: .leading, spacing: 2) {
              HStack(spacing: 6) {
                Text("Early warning")
                if !subscription.isPro { ProBadge() }
              }
              .font(.headline)
              Text("A heads-up when a stock gets close to your zone, so you have time to decide. For every stock.")
                .font(.footnote)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
          .tint(Palette.buy)
        }

        // Flock alerts appear once the flock is live.
        ForEach(AlertCategory.allCases.filter { $0 != .zones && ($0 != .crowd || flock.isAvailable) }) { category in
          let kinds = AlertKind.smart.filter { $0.category == category && (holding.isOwned || !$0.needsCost) }
          Section {
            SmartChips(kinds: kinds, selection: $draft.smart, isPro: subscription.isPro)
              .listRowInsets(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
            // What each picked alert does, right where it was picked.
            ForEach(kinds.filter { draft.smart.contains($0) }) { kind in
              SelectedAlertRow(kind: kind, threshold: threshold(for: kind)) {
                withAnimation(.snappy) { _ = draft.smart.remove(kind) }
              }
            }
          } header: {
            HStack(spacing: 4) {
              Text(category.title).dipwiseSectionTitle()
              Spacer()
              let allInGroup = kinds.allSatisfy { draft.smart.contains($0) }
              Button(allInGroup ? "Clear" : "Select All") {
                withAnimation(.snappy) {
                  if allInGroup { draft.smart.subtract(kinds) } else { draft.smart.formUnion(kinds) }
                }
              }
              .font(.subheadline.weight(.semibold))
              .textCase(nil)
              .frame(minHeight: 44)
              .contentShape(.rect)
              .accessibilityLabel(allInGroup ? "Clear \(category.title)" : "Select all \(category.title)")
              InfoButton(topic: .category(category))
            }
          }
          .id(category)
        }

        // Honest about timing, so nobody expects an RSI alert to the minute.
        Section {
          if PushAlerts.isEnabled {
            Label("Buy and sell zones are checked on Owlfolio's server every 15 minutes while markets are open, then sent as a notification.",
                  systemImage: "bolt.badge.clock.fill")
          }
          Label(PushAlerts.isEnabled
                ? "Smart alerts are checked on this device when iOS lets Owlfolio refresh in the background. That's usually within an hour, sometimes later. Opening Owlfolio checks them right away."
                : "Alerts are checked on this device when iOS lets Owlfolio refresh in the background. That's usually within an hour, sometimes later. Opening Owlfolio checks them right away.",
                systemImage: "clock.arrow.circlepath")
        } header: {
          Text("How Alerts Reach You").dipwiseSectionTitle()
        }
        .font(.footnote)
        .foregroundStyle(Palette.secondaryText)
      }
      .dipwiseRows()
    }
    .dipwiseListStyle()
    #if DEBUG
    .task {
      // Development only: `-scrollToSmart` opens on the smart alerts, for screenshots.
      let arguments = ProcessInfo.processInfo.arguments
      // After the sheet has finished sliding up, or the scroll is lost.
      try? await Task.sleep(for: .seconds(2.5))
      if arguments.contains("-scrollToSmart") {
        reader.scrollTo(AlertCategory.allCases.first { $0 != .zones }, anchor: .top)
      } else if arguments.contains("-scrollToZones") {
        // `-scrollToZones` opens on the buy and sell zones, whole, for screenshots.
        reader.scrollTo("sellSection", anchor: .bottom)
      }
    }
    #endif
    }
    .navigationTitle(isNewStock ? "Set Alerts" : "Alerts for \(holding.symbol)")
    .navigationBarTitleDisplayMode(.inline)
    #if os(macOS)
    // On the Mac the round X closes, and for a stock just added it skips the alerts like Skip does.
    .dipwiseSheetClose { isNewStock ? skip() : onFinish() }
    #else
    .toolbar {
      ToolbarItem(placement: .cancellationAction) {
        if isNewStock {
          Button("Skip", action: skip)
        } else {
          Button(role: .close, action: onFinish)
        }
      }
    }
    #endif
    .dipwiseSheetConfirm(needsPro ? "Unlock" : "Save", isDisabled: rules.isEmpty || quote == nil) {
      if needsPro { tour = .alerts } else { save(waitForNextTime: !alertNow) }
    }
    .navigationBarBackButtonHidden(isNewStock)
    .dipwiseSheet(isPresented: $showsPaywall) { PaywallView() }
    .dipwiseSheet(item: $tour) { ProFeatureTour(feature: $0) }
    .onAppear {
      guard !didLoad else { return }
      didLoad = true
      draft.smart = Set(holding.smartAlerts.map(\.kind))
      for alert in holding.smartAlerts {
        if let tuning = alert.kind.tuning { draft.thresholds[alert.kind] = tuning.value(of: alert.rule) }
      }
      // With no alerts yet, start with a buy zone. Otherwise show exactly what's set.
      let hasAlerts = !holding.activeAlerts.isEmpty
      let buyPrice = holding.activeAlerts.first { $0.kind == .priceBelow }
      let sellPrice = holding.activeAlerts.first { $0.kind == .priceAbove }
      draft.buyExact = holding.buyZone?.kind == .priceBelow
      draft.sellExact = holding.sellZone?.kind == .priceAbove
      draft.buyZone = hasAlerts ? (holding.buyZone != nil || buyPrice != nil) : true
      draft.sellZone = hasAlerts ? (holding.sellZone != nil || sellPrice != nil) : false
      guard let quote else { return }
      defer {
        if let buyPrice, draft.buyExact { draft.buyLower = round(buyPrice.rule.lower) }
        if let sellPrice, draft.sellExact { draft.sellLower = round(sellPrice.rule.lower) }
      }
      if let zone = holding.buyZone {
        draft.buyLower = zone.targetPrice
        draft.buyUpper = zone.kind.isZone ? max(zone.upperPrice, zone.targetPrice * 1.01) : round(zone.targetPrice * 1.05)
        budget = zone.budget > 0 ? zone.budget : nil
      } else {
        draft.buyLower = round(quote.price * 0.90)
        draft.buyUpper = round(quote.price * 0.95)
      }
      if let zone = holding.sellZone {
        draft.sellLower = zone.targetPrice
        draft.sellUpper = zone.kind.isZone ? max(zone.upperPrice, zone.targetPrice * 1.01) : round(zone.targetPrice * 1.05)
      } else {
        draft.sellLower = round(quote.price * 1.10)
        draft.sellUpper = round(quote.price * 1.18)
      }
      if let suggestion { apply(suggestion) }
    }
  }

  /// The threshold for a picked smart alert, starting at Dippy's default.
  private func threshold(for kind: AlertKind) -> Binding<Double>? {
    guard let tuning = kind.tuning else { return nil }
    let fallback = tuning.value(of: AlertRule.defaults(for: kind, price: quote?.price ?? 0, cost: holding.averageCost))
    return Binding(get: { draft.thresholds[kind] ?? fallback }, set: { draft.thresholds[kind] = $0 })
  }

  /// Turns on the suggested alert, keeping everything already planned.
  private func apply(_ rule: AlertRule) {
    switch rule.kind {
    case .buyZone:
      draft.buyZone = true
      draft.buyLower = round(rule.lower)
      draft.buyUpper = round(max(rule.upper, rule.lower * 1.01))
    case .sellZone:
      draft.sellZone = true
      draft.sellLower = round(rule.lower)
      draft.sellUpper = round(max(rule.upper, rule.lower * 1.01))
    default:
      draft.smart.insert(rule.kind)
    }
  }

  /// Price alerts the price is already past, like "below $150" with the stock at $140.
  private func reachedNow() -> [AlertRule] {
    guard let quote else { return [] }
    return rules.map(\.rule).filter { !$0.kind.firesOnChangeOnly && !$0.kind.needsCrowd && $0.isMet(by: quote) }
  }

  /// `waitForNextTime`: reached alerts count as already met, so they fire the next time the price leaves and comes
  /// back, not right now.
  /// Keeps the stock just added without setting alerts yet.
  private func skip() {
    ToastCenter.shared.show("Added \(holding.symbol)", systemImage: "checkmark.circle.fill")
    onFinish()
  }

  private func save(waitForNextTime: Bool = false) {
    guard let quote else { return }
    let reachedKinds = Set(reachedNow().map(\.kind))
    for item in rules {
      let existing = holding.activeAlerts.first { $0.kind == item.rule.kind }
      if let existing {
        existing.rule = item.rule
        if item.budget > 0 { existing.budget = item.budget }
        existing.conditionMet = waitForNextTime && reachedKinds.contains(item.rule.kind)
        existing.prime(with: quote)
        continue
      }
      let alert = PriceAlert(rule: item.rule, priceAtCreation: quote.price)
      alert.budget = item.budget
      alert.holding = holding
      alert.prime(with: quote)
      if waitForNextTime && reachedKinds.contains(item.rule.kind) { alert.conditionMet = true }
      modelContext.insert(alert)
      progress.record(.alertCreated)
      Task { await flock.share(alert) }
    }
    // Remove what the user switched off, or replaced: a range by one price, or one price by a range.
    // `holding.buyZone` also means an exact buy price, so match the kinds themselves: otherwise saving one price would
    // delete the very alert it just made.
    for alert in holding.activeAlerts where alert.kind == .buyZone && (!draft.buyZone || draft.buyExact) { modelContext.delete(alert) }
    for alert in holding.activeAlerts where alert.kind == .sellZone && (!draft.sellZone || draft.sellExact) { modelContext.delete(alert) }
    for alert in holding.activeAlerts where alert.kind == .priceBelow && !(draft.buyZone && draft.buyExact) { modelContext.delete(alert) }
    for alert in holding.activeAlerts where alert.kind == .priceAbove && !(draft.sellZone && draft.sellExact) { modelContext.delete(alert) }
    try? modelContext.save()
    SnapshotPublisher.publish(context: modelContext)
    ToastCenter.shared.show(isNewStock ? "Added \(holding.symbol)" : "Alerts saved for \(holding.symbol)", systemImage: "checkmark.circle.fill")
    Task { await NotificationManager.requestAuthorization() }
    onFinish()
  }
}

/// A picked smart alert with what it does, and a quick way to remove it.
private struct SelectedAlertRow: View {
  var kind: AlertKind
  /// The alert's own threshold, when people can set it.
  var threshold: Binding<Double>?
  var remove: () -> Void

  var body: some View {
  HStack(alignment: .top, spacing: 12) {
    Image(systemName: kind.systemImage)
      .font(.footnote.weight(.bold))
      .foregroundStyle(kind.side.color)
      .frame(width: 30, height: 30)
      .background(kind.side.color.opacity(0.14), in: .circle)
    VStack(alignment: .leading, spacing: 2) {
      Text(kind.title)
        .font(.subheadline.weight(.semibold))
      Text(kind.explanation)
        .font(.footnote)
        .foregroundStyle(Palette.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
      if let threshold, let tuning = kind.tuning {
        Stepper(value: threshold, in: tuning.range, step: tuning.step) {
          Text("Alert at \(Text(kind.thresholdText(threshold.wrappedValue)).bold().foregroundStyle(kind.side.color))")
            .font(.subheadline)
            .monospacedDigit()
        }
        .padding(.top, 4)
      }
    }
    Spacer(minLength: 0)
    Button("Remove \(kind.title)", systemImage: "xmark.circle.fill", action: remove)
      .labelStyle(.iconOnly)
      .font(.title3)
      .foregroundStyle(Palette.secondaryText)
      .buttonStyle(.plain)
  }
  .padding(.vertical, 2)
  .transition(.opacity.combined(with: .move(edge: .top)))
  }
}

/// Toggleable chips for picking several smart alerts at once.
struct SmartChips: View {
  var kinds: [AlertKind]
  @Binding var selection: Set<AlertKind>
  var isPro: Bool

  var body: some View {
  FlowLayout(spacing: 8) {
    ForEach(kinds) { kind in
      let isOn = selection.contains(kind)
      Button {
        withAnimation(.snappy) {
          if isOn { selection.remove(kind) } else { selection.insert(kind) }
        }
      } label: {
        HStack(spacing: 6) {
          Image(systemName: kind.systemImage)
          Text(kind.title)
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .foregroundStyle(isOn ? .white : kind.side.textColor)
        .background(isOn ? AnyShapeStyle(kind.side.color) : AnyShapeStyle(kind.side.color.opacity(0.12)), in: .capsule)
      }
      .buttonStyle(.plain)
      .accessibilityAddTraits(isOn ? .isSelected : [])
      .accessibilityHint(kind.explanation)
    }
  }
  .sensoryFeedback(.selection, trigger: selection)
  }
}

/// Lays out views in rows, wrapping to the next line when they don't fit.
struct FlowLayout: Layout {
  var spacing: CGFloat = 8

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.width ?? .infinity
    var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
    for subview in subviews {
      let size = subview.sizeThatFits(.unspecified)
      if x + size.width > width, x > 0 {
        x = 0
        y += rowHeight + spacing
        rowHeight = 0
      }
      x += size.width + spacing
      maxX = max(maxX, x - spacing)
      rowHeight = max(rowHeight, size.height)
    }
    return CGSize(width: min(maxX, width), height: y + rowHeight)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
    for subview in subviews {
      let size = subview.sizeThatFits(.unspecified)
      if x + size.width > bounds.maxX, x > bounds.minX {
        x = bounds.minX
        y += rowHeight + spacing
        rowHeight = 0
      }
      subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
      x += size.width + spacing
      rowHeight = max(rowHeight, size.height)
    }
  }
}

/// The bell in a soft green circle that leads both one-tap rows in the plan builder.
/// "Dippy's pick" and "Every alert", side by side: the same card, the same switch, each with its own symbol.
private struct PlanShortcuts: View {
  var recommendedCount: Int
  var everyCount: Int
  var isOwned: Bool
  var isRecommendedOn: Bool
  var isEveryOn: Bool
  var addRecommended: () -> Void
  var toggleEvery: () -> Void
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
    layout {
      tile(
        title: "Dippy's pick",
        detail: isOwned ? "Buy and sell zones, plus \(recommendedCount) smart alerts dip buyers rely on."
                        : "A buy zone, plus \(recommendedCount) smart alerts dip buyers rely on.",
        isOn: isRecommendedOn,
        perform: addRecommended
      ) {
        LivelyOwl(mood: .calm)
          .frame(width: 38, height: 44)
      }
      tile(
        title: "Every alert",
        detail: "All \(everyCount) alerts for this stock, so you miss nothing.",
        isOn: isEveryOn,
        perform: toggleEvery
      ) {
        Image(systemName: "bell.badge.fill")
          .font(.title3.weight(.semibold))
          .foregroundStyle(.tint)
          .frame(width: 44, height: 44)
          .background(Palette.buy.opacity(0.14), in: .circle)
      }
    }
  }

  private func tile<Icon: View>(title: LocalizedStringKey, detail: LocalizedStringKey, isOn: Bool,
                                perform: @escaping () -> Void, @ViewBuilder icon: () -> Icon) -> some View {
    Button(action: perform) {
      VStack(alignment: .leading, spacing: 8) {
        icon()
          .accessibilityHidden(true)
        Text(title)
          .font(.headline)
          .foregroundStyle(.primary)
        Text(detail)
          .font(.footnote)
          .foregroundStyle(Palette.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 4)
        Label(isOn ? "On" : "Turn On", systemImage: isOn ? "checkmark" : "plus")
          .font(.subheadline.weight(.bold))
          .foregroundStyle(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(Palette.onTint))
          .frame(maxWidth: .infinity, minHeight: 40)
          .background(isOn ? AnyShapeStyle(Palette.buy.opacity(0.14)) : AnyShapeStyle(.tint), in: .capsule)
      }
      .padding(16)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      // Flat, like the form's own rows: a shadow would be cut off at the row's edges and show as a box behind.
      .background(Palette.card, in: .rect(cornerRadius: 22, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
          .strokeBorder(isOn ? Palette.buy : Color.primary.opacity(0.06), lineWidth: isOn ? 2 : 1)
      }
      .contentShape(.rect(cornerRadius: 22))
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(title))
    .accessibilityValue(isOn ? Text("On") : Text("Off"))
    .accessibilityHint(Text(detail))
    .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    .sensoryFeedback(.selection, trigger: isOn)
  }
}

private struct PlanShortcutIcon: View {
  var systemImage: String

  var body: some View {
    Image(systemName: systemImage)
      .font(.body.weight(.semibold))
      .foregroundStyle(.tint)
      .frame(width: 40, height: 40)
      .background(Palette.buy.opacity(0.14), in: .circle)
      .accessibilityHidden(true)
  }
}
