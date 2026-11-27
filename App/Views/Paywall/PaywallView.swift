import StoreKit
import SwiftUI

/// The Owlfolio Pro offer: what Pro adds at a glance, on any screen size without scrolling, the plans always in view at
/// the bottom, and the full comparison further down for those who want it.
struct PaywallView: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(SubscriptionManager.self) private var subscription
  @Environment(FlockService.self) private var flock
  @State private var products: [Product] = []
  @State private var selectedID = SubscriptionManager.yearlyID
  @State private var isLoading = true
  @State private var isPurchasing = false
  @State private var errorMessage: String?
  @State private var flaps = 0
  @State private var didPurchase = false

  private var selected: Product? { products.first { $0.id == selectedID } }

  @State private var showsPrivacy = false
  @State private var showsManage = false

  /// Short screens, like iPhone Duo's outer display, leave Dippy out of the header so the features show.
  @State private var isShort = false
  /// The comparison opens on its six most wanted rows; the rest is one tap away, so the sheet stays short.
  @State private var showsAllFeatures = false

  var body: some View {
    // In a navigation stack only for its bar: the same X in the same place as every other sheet.
    NavigationStack {
      Group {
    ScrollView {
      VStack(spacing: 26) {
        header
          .padding(.top, 4)
        // With plans to choose, they sit in the bar fixed at the bottom; only the other states show here.
        if subscription.activeProductID != nil || (products.isEmpty && !isTestMode) { plans }
        // The order people decide in: the three biggest reasons, then that trying is free and safe, then the details.
        highlights
        if let offer = selected?.subscription?.introductoryOffer, offer.paymentMode == .freeTrial {
          trialTimeline(offer)
        }
        comparison
        HStack(spacing: 18) {
          Button("Restore Purchases") {
            Task {
              await subscription.restore()
              if subscription.isPro { dismiss() }
            }
          }
          Link("Terms", destination: AppLinks.termsOfUse)
          Button("Privacy") { showsPrivacy = true }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.white.opacity(0.8))
        .dipwiseSheet(isPresented: $showsPrivacy) {
          NavigationStack { Group { PrivacyPolicyView() }.dipwiseSheetBars() }
        }
      }
      .padding(.horizontal, 22)
      .padding(.bottom, 24)
      .frame(maxWidth: 560)
      .frame(maxWidth: .infinity)
      .dipwiseNoSideScroll()
    }
    .scrollIndicators(.hidden)
    .onGeometryChange(for: Bool.self) { $0.size.height < 760 } action: { isShort = $0 }
    .safeAreaInset(edge: .bottom, spacing: 0) {
      if subscription.activeProductID == nil && (!products.isEmpty || isTestMode) { purchaseBar }
    }
    .background(Brand.nightMiddle.ignoresSafeArea())
    .toolbar {
      ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
    }
      }
      .dipwiseSheetBars()
    }
    .dipwiseManageSubscriptions(isPresented: $showsManage)
    .foregroundStyle(.white)
    .background(Brand.nightMiddle.ignoresSafeArea())
    // A proper Mac window, wide enough for the devices on the Pro pages that follow a purchase.
    .dipwiseMacSheet(width: 640, height: 760)
    .environment(\.colorScheme, .dark)
    .dipwiseNavySheet()
    .overlay {
      if didPurchase {
        ProWelcomeView { dismiss() }
          .transition(.opacity)
      }
    }
    .task { await loadProducts() }
    // Opened by the user, it counts as seen, so the next invitation waits.
    .onAppear { ProInvitation.noteShown() }
    .task { await flapForever() }
  }

  /// Always visible, so the next step is one tap away wherever the user has scrolled.
  private var purchaseBar: some View {
    VStack(spacing: 10) {
      // The plans side by side, always in view with the button, the way the best subscriptions do it.
      HStack(spacing: 10) {
        if isTestMode {
          #if DEBUG
          PlanTile(name: "Yearly", price: "€49.99", period: "per year", isSelected: selectedID == SubscriptionManager.yearlyID,
                   badge: "Save 40%", perMonth: "7-day free · €4.17/mo") { withAnimation(.snappy) { selectedID = SubscriptionManager.yearlyID } }
          PlanTile(name: "Monthly", price: "€6.99", period: "per month", isSelected: selectedID == SubscriptionManager.monthlyID,
                   badge: nil, perMonth: String(localized: "Cancel anytime")) { withAnimation(.snappy) { selectedID = SubscriptionManager.monthlyID } }
          #endif
        } else {
          ForEach(products) { product in
            PlanTile(product: product, isSelected: product.id == selectedID, badge: badge(for: product), perMonth: perMonth(for: product)) {
              withAnimation(.snappy) { selectedID = product.id }
            }
          }
        }
      }
      .padding(.bottom, 2)
      Button(action: purchase) {
        Group {
          if isPurchasing {
            ProgressView().tint(Brand.owlInk)
          } else {
            Text(ctaTitle)
          }
        }
        .font(.headline)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
      }
      .buttonStyle(.dipwisePrimary)
      .tint(Palette.buy)
      .foregroundStyle(Brand.owlInk)
      .disabled((selected == nil && !isTestMode) || isPurchasing)

      if let errorMessage {
        Text(errorMessage)
          .font(.footnote)
          .foregroundStyle(Palette.loss)
          .multilineTextAlignment(.center)
      }

      Text(finePrint)
        .font(.caption)
        .foregroundStyle(.white.opacity(0.8))
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }
    .padding(.horizontal, 22)
    .padding(.top, 12)
    .padding(.bottom, 8)
    .frame(maxWidth: 560)
    .frame(maxWidth: .infinity)
    .background {
      // Solid behind the plans, with a short fade above so the list scrolls away under it softly.
      VStack(spacing: 0) {
        LinearGradient(colors: [Brand.nightMiddle.opacity(0), Brand.nightMiddle], startPoint: .top, endPoint: .bottom)
          .frame(height: 28)
        Brand.nightMiddle
      }
      .padding(.top, -28)
      .ignoresSafeArea()
    }
  }

  // MARK: Sections

  private var header: some View {
    VStack(spacing: 8) {
      LivelyOwl(hopsOnTap: true, mood: .calm)
        .frame(width: 70, height: 80)
        .owlFlight(trigger: flaps, height: 10)
        .padding(.top, 14)
        .accessibilityHidden(true)
      HStack(spacing: 8) {
        Text(verbatim: "Owlfolio")
          .font(.title.bold())
        Text("PRO")
          .font(.subheadline.weight(.heavy))
          .foregroundStyle(Brand.owlInk)
          .padding(.horizontal, 9)
          .padding(.vertical, 3)
          .background(Palette.amber, in: .capsule)
      }
      .accessibilityElement(children: .combine)
      .accessibilityLabel("Owlfolio Pro")
      .accessibilityAddTraits(.isHeader)
      Text("Buy every dip with a plan.")
        .font(.title2.bold())
        .multilineTextAlignment(.center)
        .padding(.top, 4)
      Text("Dippy watches every stock you own, all day, and tells you the moment your price arrives.")
        .font(.subheadline.weight(.medium))
        .foregroundStyle(.white.opacity(0.85))
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  /// The three reasons most people go Pro, big and scannable, before any table.
  private var highlights: some View {
    let items: [(String, LocalizedStringKey, LocalizedStringKey)] = [
      ("bell.badge.fill", "Unlimited alerts", "As many as you like, on every stock you own. Free keeps 10 at a time."),
      ("dice.fill", "Your odds, before you wait", "The chance each buy and sell zone is reached, and how long it usually takes."),
      ("person.text.rectangle.fill", "See how you really invest", "Your investor DNA, blind spots, risk and a dividend calendar."),
    ]
    return VStack(alignment: .leading, spacing: 16) {
      ForEach(Array(items.enumerated()), id: \.offset) { _, item in
        HStack(alignment: .top, spacing: 14) {
          Image(systemName: item.0)
            .font(.title3.weight(.semibold))
            .foregroundStyle(Brand.owlInk)
            .frame(width: 44, height: 44)
            .background(Palette.buy, in: .rect(cornerRadius: 12, style: .continuous))
            .accessibilityHidden(true)
          VStack(alignment: .leading, spacing: 2) {
            Text(item.1).font(.headline)
            Text(item.2)
              .font(.subheadline)
              .foregroundStyle(.white.opacity(0.8))
              .fixedSize(horizontal: false, vertical: true)
          }
          Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// Only what changes with Pro, with the Pro column highlighted.
  private var comparison: some View {
    // Only sell what works today: crowd features appear once the Flock is live.
    let available = ProFeature.all.filter { (flock.isAvailable || !$0.needsFlock) && (MarketData.offersRealTime || !$0.needsRealTime) }
    let rows = showsAllFeatures ? available : Array(available.prefix(6))
    return VStack(spacing: 0) {
      HStack(spacing: 0) {
        Text("Everything in Pro")
          .font(.caption.weight(.bold))
          .foregroundStyle(.white.opacity(0.8))
          .frame(maxWidth: .infinity, alignment: .leading)
        Text("Free")
          .font(.caption.weight(.bold))
          .foregroundStyle(.white.opacity(0.8))
          .frame(width: ProFeature.freeWidth)
        Text("PRO")
          .font(.caption.weight(.heavy))
          .foregroundStyle(Brand.owlInk)
          .padding(.horizontal, 10)
          .padding(.vertical, 3)
          .background(Palette.amber, in: .capsule)
          .frame(width: ProFeature.proWidth)
          .padding(.vertical, 10)
          .background(Palette.buy.opacity(0.14), in: UnevenRoundedRectangle(topLeadingRadius: 14, topTrailingRadius: 14))
      }
      ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
        HStack(spacing: 0) {
          HStack(spacing: 10) {
            Image(systemName: row.systemImage)
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(Palette.amberText)
              .frame(width: 22)
            Text(row.title)
              .font(.subheadline.weight(.medium))
              .fixedSize(horizontal: false, vertical: true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.vertical, 12)
          ProFeature.cell(row.free, isPro: false)
            .frame(width: ProFeature.freeWidth)
          ProFeature.cell(row.pro, isPro: true)
            .frame(width: ProFeature.proWidth)
            .frame(maxHeight: .infinity)
            .background(Palette.buy.opacity(0.14), in: UnevenRoundedRectangle(
              bottomLeadingRadius: index == rows.count - 1 ? 14 : 0,
              bottomTrailingRadius: index == rows.count - 1 ? 14 : 0
            ))
        }
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .top) {
          Rectangle().fill(.white.opacity(0.08)).frame(height: 1)
            .padding(.trailing, ProFeature.proWidth)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.title)
        .accessibilityValue("Free: \(row.free.spoken). Pro: \(row.pro.spoken).")
      }
    }
    .padding(.horizontal, 16)
    .padding(.top, 6)
    .padding(.bottom, 12)
    .background(.white.opacity(0.06), in: .rect(cornerRadius: 22))
    .overlay(alignment: .bottom) {
      if !showsAllFeatures && available.count > rows.count {
        Button {
          withAnimation(.smooth) { showsAllFeatures = true }
        } label: {
          Label("Show All \(available.count) Features", systemImage: "chevron.down")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Palette.buy)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(Brand.nightMiddle, in: .capsule)
            .overlay(Capsule().strokeBorder(.white.opacity(0.12)))
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .offset(y: 22)
      }
    }
    .padding(.bottom, !showsAllFeatures && available.count > rows.count ? 22 : 0)
  }

  private func trialTimeline(_ offer: Product.SubscriptionOffer) -> some View {
    let days = offer.period.unit == .week ? offer.period.value * 7 : offer.period.value
    let steps: [(String, String, String)] = [
      ("lock.open.fill", "Today", "Everything unlocks. Dippy gets to work."),
      ("bell.fill", "Day \(max(days - 2, 1))", "We'll remind you before the trial ends."),
      ("star.fill", "Day \(days)", "Your subscription starts. Cancel any time before."),
    ]
    return VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
        HStack(alignment: .top, spacing: 14) {
          VStack(spacing: 0) {
            Image(systemName: step.0)
              .font(.subheadline.weight(.bold))
              .foregroundStyle(Brand.owlInk)
              .frame(width: 32, height: 32)
              .background(index == 0 ? Palette.buy : Palette.amber, in: .circle)
            if index < steps.count - 1 {
              Rectangle().fill(.white.opacity(0.2)).frame(width: 2, height: 28)
            }
          }
          VStack(alignment: .leading, spacing: 2) {
            Text(step.1).font(.headline)
            Text(step.2).font(.subheadline).foregroundStyle(.white.opacity(0.8))
          }
          Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
      }
    }
    .padding(16)
    .background(.white.opacity(0.06), in: .rect(cornerRadius: 20))
  }

  private func flapForever() async {
    while !Task.isCancelled {
      try? await Task.sleep(for: .seconds(9))
      flaps += 1
    }
  }

  // MARK: Plans

  @ViewBuilder
  private var plans: some View {
    if let owned = subscription.activeProductID {
      ownedPlan(owned)
    } else if isLoading {
      ProgressView().tint(.white).frame(height: 160)
    } else if products.isEmpty {
      #if DEBUG
      testPlans
      #else
      Text("Plans couldn't be loaded. Check your connection and try again.")
        .font(.subheadline)
        .foregroundStyle(.white.opacity(0.8))
        .multilineTextAlignment(.center)
        .frame(height: 120)
      #endif
    } else {
      VStack(spacing: 12) {
        ForEach(products) { product in
          PlanCard(product: product, isSelected: product.id == selectedID, badge: badge(for: product), detail: LocalizedStringKey(detail(for: product))) {
            withAnimation(.snappy) { selectedID = product.id }
          }
        }
      }
    }
  }

  /// Someone who already has Pro sees their plan and where to change it, never a second purchase.
  private func ownedPlan(_ id: String) -> some View {
    let name: LocalizedStringKey = switch id {
    case SubscriptionManager.yearlyID: "Yearly"
    case SubscriptionManager.monthlyID: "Monthly"
    default: "Lifetime"
    }
    return VStack(spacing: 14) {
      Image(systemName: "checkmark.seal.fill")
        .font(.system(size: 44))
        .foregroundStyle(Palette.buy)
        .accessibilityHidden(true)
      Text("You already have Owlfolio Pro").font(.title3.bold())
      Text(name).font(.headline).foregroundStyle(Palette.buy)
      if id != SubscriptionManager.lifetimeID {
        Text("To switch between monthly and yearly, change your plan in your Apple Account. You won't be charged twice.")
          .font(.subheadline)
          .foregroundStyle(.white.opacity(0.8))
          .multilineTextAlignment(.center)
        Button("Manage Subscription") { showsManage = true }
          .buttonStyle(.dipwisePrimary)
      }
    }
    .padding(20)
    .frame(maxWidth: .infinity)
    .background(.white.opacity(0.06), in: .rect(cornerRadius: 22))
  }

  #if DEBUG
  /// Development only: when the store can't load, such as in a Mac build run outside Xcode, this walks the purchase
  /// through to the welcome and unlocks Pro, without charging anything. Settings > Developer turns it off again.
  private var testPlans: some View {
    VStack(spacing: 12) {
      Label("Test mode: nothing is charged", systemImage: "hammer.fill")
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Palette.amberText)
      ForEach([("Yearly", "€49.99 with a 7-day free trial"), ("Monthly", "€6.99")], id: \.0) { plan in
        Button {
          subscription.previewPro = true
          withAnimation(.smooth) { didPurchase = true }
        } label: {
          HStack {
            VStack(alignment: .leading, spacing: 2) {
              Text(verbatim: plan.0).font(.headline)
              Text(verbatim: plan.1).font(.subheadline).foregroundStyle(.white.opacity(0.8))
            }
            Spacer()
            Text(verbatim: "Test Buy").font(.subheadline.weight(.bold)).foregroundStyle(Brand.mint)
          }
          .padding(14)
          .background(.white.opacity(0.08), in: .rect(cornerRadius: 16))
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
      }
    }
  }
  #endif

  private func badge(for product: Product) -> String? {
    guard product.id == SubscriptionManager.yearlyID,
          let monthly = products.first(where: { $0.id == SubscriptionManager.monthlyID }) else { return nil }
    let yearlyAsMonthly = product.price / 12
    let saving = 1 - NSDecimalNumber(decimal: yearlyAsMonthly / monthly.price).doubleValue
    return saving > 0.05 ? "Save \(saving.formatted(.percent.precision(.fractionLength(0))))" : "Best value"
  }

  private func detail(for product: Product) -> String {
    switch product.id {
    case SubscriptionManager.yearlyID:
      let monthly = (product.price / 12).formatted(product.priceFormatStyle)
      if let offer = product.subscription?.introductoryOffer, offer.paymentMode == .freeTrial {
        return "\(trialText(offer)) free, then \(product.displayPrice)/year (\(monthly)/mo)"
      }
      return "\(product.displayPrice)/year · \(monthly)/mo"
    case SubscriptionManager.monthlyID:
      return "\(product.displayPrice)/month"
    default:
      return "\(product.displayPrice) once · yours forever"
    }
  }

  /// The yearly price as a monthly one, or the trial, under each tile's price.
  private func perMonth(for product: Product) -> String {
    switch product.id {
    case SubscriptionManager.yearlyID:
      let monthly = (product.price / 12).formatted(product.priceFormatStyle)
      if let offer = product.subscription?.introductoryOffer, offer.paymentMode == .freeTrial {
        return String(localized: "\(trialText(offer)) free · \(monthly)/mo")
      }
      return String(localized: "\(monthly)/mo")
    case SubscriptionManager.monthlyID: return String(localized: "Cancel anytime")
    default: return String(localized: "Yours forever")
    }
  }

  private func trialText(_ offer: Product.SubscriptionOffer) -> String {
    let period = offer.period
    switch period.unit {
    case .day: return String(localized: "\(period.value)-day")
    case .week: return period.value == 1 ? String(localized: "7-day") : String(localized: "\(period.value)-week")
    case .month: return String(localized: "\(period.value)-month")
    default: return String(localized: "Free trial")
    }
  }

  private var ctaTitle: LocalizedStringKey {
    if let offer = selected?.subscription?.introductoryOffer, offer.paymentMode == .freeTrial {
      // The same words as every "Try" button that led here, so the promise reads the same at the moment of purchase.
      if offer.period.unit == .week && offer.period.value == 1 || offer.period.unit == .day && offer.period.value == 7 {
        return "Try 7 Days for Free"
      }
      return "Start \(trialText(offer)) Free Trial"
    }
    return selected?.id == SubscriptionManager.lifetimeID ? "Unlock Forever" : "Continue"
  }

  private var finePrint: LocalizedStringKey {
    if selected?.id == SubscriptionManager.lifetimeID {
      return "One-time purchase. No subscription."
    }
    return "Renews automatically. Cancel anytime in Settings at least 24 hours before renewal."
  }

  // MARK: StoreKit

  private func loadProducts() async {
    defer { isLoading = false }
    do {
      let loaded = try await Product.products(for: SubscriptionManager.offeredIDs)
      products = SubscriptionManager.offeredIDs.compactMap { id in loaded.first { $0.id == id } }
      if selected == nil, let first = products.first { selectedID = first.id }
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  /// Development only: the store couldn't load (the simulator without a StoreKit file), so the bar walks a pretend
  /// purchase through to the welcome without charging anything.
  private var isTestMode: Bool {
    #if DEBUG
    !isLoading && products.isEmpty
    #else
    false
    #endif
  }

  private func purchase() {
    #if DEBUG
    if isTestMode {
      subscription.previewPro = true
      withAnimation(.smooth) { didPurchase = true }
      return
    }
    #endif
    guard let selected else { return }
    isPurchasing = true
    errorMessage = nil
    Task {
      defer { isPurchasing = false }
      do {
        let options: Set<Product.PurchaseOption> = AccountStore.shared.account.map { [.appAccountToken($0.purchaseToken)] } ?? []
        switch try await selected.purchase(options: options) {
        case .success(let verification):
          if case .verified(let transaction) = verification {
            await transaction.finish()
          }
          await subscription.refreshEntitlements()
          if let offer = selected.subscription?.introductoryOffer, offer.paymentMode == .freeTrial {
            await NotificationManager.scheduleTrialReminder(daysUntilEnd: offer.period.unit == .week ? offer.period.value * 7 : offer.period.value)
          }
          withAnimation(.smooth) { didPurchase = true }
        case .pending:
          errorMessage = "Your purchase is pending approval."
        default:
          break
        }
      } catch {
        errorMessage = error.localizedDescription
      }
    }
  }
}

/// One plan in the fixed bar: its name, its price large, and what that means per month.
private struct PlanTile: View {
  var name: String
  var price: String
  var period: LocalizedStringKey
  var isSelected: Bool
  var badge: String?
  var perMonth: String
  var action: () -> Void

  init(product: Product, isSelected: Bool, badge: String?, perMonth: String, action: @escaping () -> Void) {
    // The plan's own word, short enough for the tile; the store's full name is on the purchase sheet.
    let name = product.id == SubscriptionManager.yearlyID ? String(localized: "Yearly")
      : product.id == SubscriptionManager.monthlyID ? String(localized: "Monthly") : String(localized: "Lifetime")
    self.init(name: name, price: product.displayPrice,
              period: product.id == SubscriptionManager.yearlyID ? "per year" : product.id == SubscriptionManager.monthlyID ? "per month" : "once",
              isSelected: isSelected, badge: badge, perMonth: perMonth, action: action)
  }

  init(name: String, price: String, period: LocalizedStringKey, isSelected: Bool, badge: String?, perMonth: String, action: @escaping () -> Void) {
    self.name = name
    self.price = price
    self.period = period
    self.isSelected = isSelected
    self.badge = badge
    self.perMonth = perMonth
    self.action = action
  }

  var body: some View {
    Button(action: action) {
      VStack(spacing: 3) {
        Text(name)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.white.opacity(0.85))
        Text(price)
          .font(.title3.bold().monospacedDigit())
          .lineLimit(1)
          .dipwiseScale(0.7)
        Text(period)
          .font(.caption)
          .foregroundStyle(.white.opacity(0.7))
        Text(perMonth)
          .font(.caption.weight(.semibold))
          .foregroundStyle(isSelected ? Brand.mint : .white.opacity(0.75))
          .lineLimit(2)
          .multilineTextAlignment(.center)
          .dipwiseScale(0.8)
      }
      .frame(maxWidth: .infinity, minHeight: 112)
      .padding(.horizontal, 8)
      .padding(.top, badge == nil ? 12 : 18)
      .padding(.bottom, 12)
      .background(.white.opacity(isSelected ? 0.12 : 0.05), in: .rect(cornerRadius: 18))
      .overlay {
        RoundedRectangle(cornerRadius: 18)
          .strokeBorder(isSelected ? Brand.mint : .white.opacity(0.14), lineWidth: isSelected ? 2 : 1)
      }
      .overlay(alignment: .top) {
        if let badge {
          Text(badge)
            .font(.caption2.weight(.heavy))
            .foregroundStyle(Brand.owlInk)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Palette.amber, in: .capsule)
            .offset(y: -9)
        }
      }
      .contentShape(.rect(cornerRadius: 18))
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
  }
}

private struct PlanCard: View {
  var product: Product
  var isSelected: Bool
  var badge: String?
  var detail: LocalizedStringKey
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 14) {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
          .font(.title2)
          .foregroundStyle(isSelected ? Brand.mint : .white.opacity(0.4))
        VStack(alignment: .leading, spacing: 3) {
          HStack(spacing: 8) {
            Text(product.displayName.isEmpty ? product.id : product.displayName)
              .font(.headline)
            if let badge {
              Text(badge)
                .font(.caption2.weight(.heavy))
                .foregroundStyle(Brand.owlInk)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Palette.amber, in: .capsule)
            }
          }
          Text(detail)
            .font(.subheadline)
            .foregroundStyle(.white.opacity(0.8))
        }
        Spacer()
      }
      .padding(16)
      .background(.white.opacity(isSelected ? 0.14 : 0.06), in: .rect(cornerRadius: 18))
      .overlay {
        RoundedRectangle(cornerRadius: 18)
          .strokeBorder(isSelected ? Brand.mint : .white.opacity(0.12), lineWidth: isSelected ? 2 : 1)
      }
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}

/// One row of the Free vs Pro comparison.
private struct ProFeature {
  enum Value {
    case text(String)
    case included
    case missing

    var spoken: String {
      switch self {
      case .text(let text): text
      case .included: "included"
      case .missing: "not included"
      }
    }
  }

  var title: LocalizedStringKey
  var systemImage: String
  var free: Value
  var pro: Value
  var needsFlock = false
  var needsRealTime = false

  static let freeWidth: CGFloat = 62
  static let proWidth: CGFloat = 86

  static let all: [ProFeature] = [
    ProFeature(title: "Real-time prices and alerts", systemImage: "bolt.fill", free: .text("15 min"), pro: .text("Live"), needsRealTime: true),
    ProFeature(title: "Price alerts", systemImage: "bell.fill", free: .text("10"), pro: .text("Unlimited")),
        ProFeature(title: "Odds for buy and sell zones, wait time, and price range", systemImage: "dice.fill", free: .text("30 days"), pro: .text("All")),
    ProFeature(title: "Your Profile: investor DNA and blind spots", systemImage: "person.text.rectangle.fill", free: .text("Preview"), pro: .included),
    ProFeature(title: "Passive income planner", systemImage: "leaf.circle.fill", free: .missing, pro: .included),
    ProFeature(title: "Live signals on your stocks", systemImage: "dot.radiowaves.left.and.right", free: .text("2"), pro: .text("All")),
    ProFeature(title: "Top investors' portfolios and moves", systemImage: "trophy.fill", free: .text("Preview"), pro: .included, needsFlock: true),
    ProFeature(title: "Follow investors and get their moves", systemImage: "bell.and.waves.left.and.right.fill", free: .missing, pro: .included, needsFlock: true),
    ProFeature(title: "What the flock is buying and selling", systemImage: "arrow.left.arrow.right", free: .text("1"), pro: .text("All"), needsFlock: true),
    ProFeature(title: "Full crowd report and Dip Radar", systemImage: "person.3.fill", free: .text("Preview"), pro: .included, needsFlock: true),
    ProFeature(title: "Your portfolio vs any ETF or index", systemImage: "flag.checkered", free: .missing, pro: .included),
    ProFeature(title: "Heads-up before a stock reaches your zone", systemImage: "bell.badge.fill", free: .missing, pro: .included),
    ProFeature(title: "Dividend calendar", systemImage: "leaf.fill", free: .missing, pro: .included),
    ProFeature(title: "Dippy's top hat and monocle", systemImage: "crown.fill", free: .missing, pro: .included),
  ]

  @ViewBuilder
  static func cell(_ value: Value, isPro: Bool) -> some View {
    switch value {
    case .text(let text):
      Text(LocalizedStringKey(text))
        .font(.subheadline.weight(isPro ? .bold : .regular))
        .foregroundStyle(isPro ? AnyShapeStyle(Palette.buy) : AnyShapeStyle(.white.opacity(0.82)))
        .lineLimit(1)
        .dipwiseScale(0.5)
    case .included:
      Image(systemName: "checkmark.circle.fill")
        .font(.title3)
        .foregroundStyle(Palette.buy)
    case .missing:
      Image(systemName: "minus")
        .font(.subheadline.weight(.bold))
        .foregroundStyle(.white.opacity(0.8))
    }
  }
}
