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
    NavigationStack {
      PlanBuilderForm(holding: holding, isNewStock: false, suggestion: suggestion) { dismiss() }
    }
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
  /// Alerts the price has already reached as they're saved: the user decides what they mean, instead of a ping
  /// arriving the second they tap Save.
  @State private var alreadyReached: [AlertRule] = []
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
      case .buy where item.rule.kind.isZone: holding.buyZone == nil
      case .sell where item.rule.kind.isZone: holding.sellZone == nil
      default: !holding.activeAlerts.contains { $0.kind == item.rule.kind }
      }
    }.count
  }

  private var needsPro: Bool {
    guard !subscription.isPro else { return false }
    return draft.smart.contains(where: \.requiresPro) || AlertLimits.activeAlertCount(in: modelContext) + newAlertCount > FreeTier.maxActiveAlerts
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
              isRecommendedOn: isAllOn,
              isEveryOn: isEveryOn,
              addRecommended: {
                withAnimation(.snappy) {
                  draft.buyZone = true
                  if holding.isOwned { draft.sellZone = true }
                  draft.smart.formUnion(recommended)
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
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
          }
        }

        Section {
          Toggle(isOn: $draft.buyZone.animation(.snappy)) {
            Label("Buy zone", systemImage: "arrow.down.to.line.compact")
              .foregroundStyle(Palette.buy)
          }
          if draft.buyZone, let quote {
            ZoneEditorChart(values: quote.recent(64).values, side: .buy, lower: $draft.buyLower, upper: $draft.buyUpper,
                            crowdZone: flock.reports[holding.symbol]?.buyZone, format: format)
              .frame(height: 210)
              .padding(.vertical, 4)
            LabeledContent("Zone", value: "\(format(draft.buyLower)) – \(format(draft.buyUpper))")
              .foregroundStyle(Palette.buy)
            LabeledContent("Budget") {
              TextField("Optional", value: $budget, format: .currency(code: quote.currency))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
            }
          }
        } header: {
          HStack {
            Text("Buy")
            Spacer()
            InfoButton(topic: .zones)
          }
        } footer: {
          Text("Drag the green handles to the range where you'd happily buy.")
        }

        Section {
          Toggle(isOn: $draft.sellZone.animation(.snappy)) {
            Label("Sell zone", systemImage: "arrow.up.to.line.compact")
              .foregroundStyle(Palette.sell)
          }
          if draft.sellZone, let quote {
            ZoneEditorChart(values: quote.recent(64).values, side: .sell, lower: $draft.sellLower, upper: $draft.sellUpper,
                            crowdZone: flock.reports[holding.symbol]?.sellZone, format: format)
              .frame(height: 210)
              .padding(.vertical, 4)
            LabeledContent("Zone", value: "\(format(draft.sellLower)) – \(format(draft.sellUpper))")
              .foregroundStyle(Palette.sell)
          }
        } header: {
          Text("Sell").dipwiseSectionTitle()
        } footer: {
          Text("Drag the red handles to where you'd take profit.")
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
      }
      .dipwiseRows()
    }
    .dipwiseListStyle()
    #if DEBUG
    .task {
      // Development only: `-scrollToSmart` opens on the smart alerts, for screenshots.
      let arguments = ProcessInfo.processInfo.arguments
      try? await Task.sleep(for: .seconds(0.8))
      if arguments.contains("-scrollToSmart") {
        reader.scrollTo(AlertCategory.allCases.first { $0 != .zones }, anchor: .top)
      } else if arguments.contains("-scrollToZones") {
        // `-scrollToZones` opens on the buy and sell zones, whole, for screenshots.
        reader.scrollTo(AlertCategory.zones, anchor: .top)
      }
    }
    #endif
    }
    .navigationTitle(isNewStock ? "Set Alerts" : "Alerts for \(holding.symbol)")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .cancellationAction) {
        if isNewStock {
          Button("Skip") {
            ToastCenter.shared.show("Added \(holding.symbol)", systemImage: "checkmark.circle.fill")
            onFinish()
          }
        } else {
          Button(role: .close, action: onFinish)
        }
      }
      ToolbarItem(placement: .confirmationAction) {
        Button(needsPro ? "Unlock" : "Save") {
          if needsPro { showsPaywall = true } else { saveOrAsk() }
        }
        .disabled(rules.isEmpty || quote == nil)
      }
    }
    .navigationBarBackButtonHidden(isNewStock)
    .confirmationDialog(reachedTitle, isPresented: Binding(get: { !alreadyReached.isEmpty }, set: { if !$0 { alreadyReached = [] } }),
                        titleVisibility: .visible) {
      Button("Alert Me Next Time") { save(waitForNextTime: true) }
      Button("Alert Me Now") { save() }
      Button("Change the Price", role: .cancel) { alreadyReached = [] }
    } message: {
      Text("Dippy can tell you the next time \(holding.symbol) gets there, after the price has moved away and come back. Or ping you right away.")
    }
    .dipwiseSheet(isPresented: $showsPaywall) { PaywallView() }
    .onAppear {
      guard !didLoad else { return }
      didLoad = true
      draft.smart = Set(holding.smartAlerts.map(\.kind))
      for alert in holding.smartAlerts {
        if let tuning = alert.kind.tuning { draft.thresholds[alert.kind] = tuning.value(of: alert.rule) }
      }
      // With no alerts yet, start with a buy zone. Otherwise show exactly what's set.
      let hasAlerts = !holding.activeAlerts.isEmpty
      draft.buyZone = hasAlerts ? holding.buyZone != nil : true
      draft.sellZone = hasAlerts ? holding.sellZone != nil : false
      guard let quote else { return }
      if let zone = holding.buyZone {
        draft.buyLower = zone.targetPrice
        draft.buyUpper = max(zone.upperPrice, zone.targetPrice * 1.01)
        budget = zone.budget > 0 ? zone.budget : nil
      } else {
        draft.buyLower = round(quote.price * 0.90)
        draft.buyUpper = round(quote.price * 0.95)
      }
      if let zone = holding.sellZone {
        draft.sellLower = zone.targetPrice
        draft.sellUpper = max(zone.upperPrice, zone.targetPrice * 1.01)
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

  private var reachedTitle: String {
    let now = quote.map { $0.formatted($0.price) } ?? ""
    if alreadyReached.count == 1, let rule = alreadyReached.first, let quote {
      return String(localized: "\(holding.symbol) is already there: \(rule.summary(format: quote.formatted)), now \(now).")
    }
    return String(localized: "\(holding.symbol) is already past \(alreadyReached.count) of these alerts, now \(now).")
  }

  /// Price alerts the price is already past, like "below $150" with the stock at $140.
  private func reachedNow() -> [AlertRule] {
    guard let quote else { return [] }
    return rules.map(\.rule).filter { !$0.kind.firesOnChangeOnly && !$0.kind.needsCrowd && $0.isMet(by: quote) }
  }

  private func saveOrAsk() {
    let reached = reachedNow()
    if reached.isEmpty {
      save()
    } else {
      alreadyReached = reached
    }
  }

  /// `waitForNextTime`: reached alerts count as already met, so they fire the next time the price leaves and comes
  /// back, not right now.
  private func save(waitForNextTime: Bool = false) {
    guard let quote else { return }
    let reachedKinds = Set(alreadyReached.map(\.kind))
    defer { alreadyReached = [] }
    for item in rules {
      let existing: PriceAlert? = switch item.rule.kind {
      case .buyZone: holding.buyZone
      case .sellZone: holding.sellZone
      default: holding.activeAlerts.first { $0.kind == item.rule.kind }
      }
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
    // Remove zones the user switched off.
    if !draft.buyZone, let zone = holding.buyZone { modelContext.delete(zone) }
    if !draft.sellZone, let zone = holding.sellZone { modelContext.delete(zone) }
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
          if kind.requiresPro && !isPro {
            Image(systemName: "lock.fill").font(.caption2)
          }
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
/// "Dippy's pick" and "Every alert", side by side, each with its own look so they're never confused.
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
        action: isRecommendedOn ? "Added" : "Add",
        systemImage: isRecommendedOn ? "checkmark" : "plus",
        isDone: isRecommendedOn,
        dark: true,
        perform: addRecommended
      ) {
        LivelyOwl(mood: .calm)
          .frame(width: 40, height: 46)
      }
      tile(
        title: "Every alert",
        detail: isEveryOn ? "All \(everyCount) are on. Turn the smart ones off to keep just your zones."
                          : "All \(everyCount) alerts for this stock, if you want to miss nothing.",
        action: isEveryOn ? "Turn Off" : "Turn On",
        systemImage: isEveryOn ? "bell.slash.fill" : "bell.fill",
        isDone: false,
        dark: false,
        perform: toggleEvery
      ) {
        Image(systemName: "bell.and.waves.left.and.right.fill")
          .font(.title3.weight(.semibold))
          .foregroundStyle(Brand.owlInk)
          .frame(width: 44, height: 44)
          .background(Palette.amber, in: .circle)
      }
    }
  }

  private func tile<Icon: View>(title: LocalizedStringKey, detail: LocalizedStringKey, action: LocalizedStringKey,
                                systemImage: String, isDone: Bool, dark: Bool, perform: @escaping () -> Void,
                                @ViewBuilder icon: () -> Icon) -> some View {
    Button(action: perform) {
      VStack(alignment: .leading, spacing: 10) {
        icon()
          .accessibilityHidden(true)
        Text(title)
          .font(.headline)
          .foregroundStyle(dark ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
        Text(detail)
          .font(.footnote)
          .foregroundStyle(dark ? AnyShapeStyle(.white.opacity(0.82)) : AnyShapeStyle(Palette.secondaryText))
          .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
        Label(action, systemImage: systemImage)
          .font(.subheadline.weight(.bold))
          .foregroundStyle(dark ? Brand.owlInk : .white)
          .frame(maxWidth: .infinity, minHeight: 40)
          .background(dark ? AnyShapeStyle(Brand.mint) : AnyShapeStyle(Palette.buy), in: .capsule)
          .opacity(isDone ? 0.75 : 1)
      }
      .padding(16)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .background(dark ? AnyShapeStyle(Brand.nightMiddle) : AnyShapeStyle(Palette.amber.opacity(0.14)),
                  in: .rect(cornerRadius: 22, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
          .strokeBorder(dark ? Color.white.opacity(0.08) : Palette.amber.opacity(0.35), lineWidth: 1)
      }
      .contentShape(.rect(cornerRadius: 22))
    }
    .buttonStyle(.plain)
    .disabled(isDone)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isButton)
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
