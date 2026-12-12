import SwiftData
import SwiftUI
import WidgetKit

/// An interactive tour that ends with the user's first stocks and buy zones being watched.
struct OnboardingView: View {
  var onFinish: () -> Void

  @Environment(\.modelContext) private var modelContext
  /// Stocks already in the store. After reinstalling, iCloud brings the old ones back while the intro shows.
  @Query private var existingHoldings: [Holding]
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.horizontalSizeClass) private var sizeClass
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(QuoteStore.self) private var quoteStore
  @Environment(FlockService.self) private var flock
  @Environment(ProgressStore.self) private var progress
  @Environment(SubscriptionManager.self) private var subscription
  @State private var model = OnboardingModel()
  @State private var page = Self.startPage
  @State private var showsPaywall = false
  /// The top safe area. iPhone Duo's outer display keeps its status bar on the side, so its top inset is small.
  @State private var topInset: CGFloat = 50
  @State private var celebration = 0

  private let pageCount = 10

  private var isRegular: Bool { sizeClass == .regular }
  /// Development only: `-onboardingPage 10` opens the sign-in finale.
  @State private var showsAccount = Self.startPage == 10

  /// The steps people see, in order. First a relationship: meet Dippy, tell him your name and what you came for, so
  /// everything after speaks to you. Then the "aha": pick stocks and draw your own buy zone. Then why it works (the
  /// alert, the crowd once the Flock is live, the Home Screen), a promise sealed by holding Dippy while the plan comes
  /// together, and the plan itself, really being watched. Pro is offered only after all that, when the value is clear.
  /// The chart warm-up is left out to keep the tour short. Every step fits the screen without scrolling.
  private var steps: [Int] { [0, 11, 1, 2, 4, 8] + (flock.isAvailable ? [5] : []) + [6, 13, 9] }

  private func move(by delta: Int) {
    guard let index = steps.firstIndex(of: page), steps.indices.contains(index + delta) else { return }
    page = steps[index + delta]
  }

  /// Development only: `-onboardingPage 4` opens the tour at that step, for checking layouts on every device.
  private static var startPage: Int {
    #if DEBUG
    let arguments = ProcessInfo.processInfo.arguments
    if let index = arguments.firstIndex(of: "-onboardingPage"), arguments.indices.contains(index + 1), let page = Int(arguments[index + 1]) {
      return page
    }
    #endif
    return 0
  }

  private var canContinue: Bool {
    switch page {
    case 1: !model.styles.isEmpty
    case 2: !model.selected.isEmpty
    case 5: model.vote != nil
    case 13: model.planReady
    default: true
    }
  }

  private var buttonTitle: LocalizedStringKey {
    switch page {
    case 2: model.selected.isEmpty ? "Pick at least one" : (model.selected.count == 1 ? "Watch 1 stock" : "Watch \(model.selected.count) stocks")
    case 1: model.styles.isEmpty ? "Choose at least one" : "Continue"
    case 5: model.vote == nil ? "Cast your vote" : "Continue"
    case 13: model.promised ? (model.planReady ? "See My Plan" : "Getting your plan ready…") : "Hold Dippy to promise"
    case 8: "Allow Notifications"
    case 9: "Start Watching"
    default: "Continue"
    }
  }

  var body: some View {
    ZStack {
      // The day moves on with every step, as on the App Store page: sunrise at the welcome, the moon at the end.
      IntroBackdrop(progress: Double(steps.firstIndex(of: page) ?? steps.count - 1) / Double(max(steps.count - 1, 1)))
        .animation(reduceMotion ? nil : .smooth(duration: 1.6), value: page)
      VStack(spacing: 0) {
        topBar
          .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { topInset = $0 }
        Group {
          switch page {
          case 0: WelcomeStep(model: model).fitsScreen()
          case 11: NameStep(model: model, onSubmit: advance).fitsScreen()
          case 13: PromiseStep(model: model).fitsScreen()
          case 1: StyleStep(model: model).fitsScreen()
          case 2: PickStep(model: model).fitsScreen()
          case 3: ScrubStep(model: model).fitsScreen()
          case 4: ZoneStep(model: model).fitsScreen()
          case 5: FlockStep(model: model).fitsScreen()
          case 6: WidgetShowcaseStep(model: model).fitsScreen()
          case 7: WatchShowcaseStep(model: model).fitsScreen()
          case 8: NotifyStep(model: model).fitsScreen()
          default: RevealStep(model: model, streak: max(1, progress.streak)).fitsScreen()
          }
        }
        .id(page)
        // A calm crossfade, like Apple's own setup screens: the forest and the button stay put, the step dissolves
        // into the next one in place, nothing slides.
        .transition(.opacity)
        .frame(maxWidth: isRegular ? 680 : 560, maxHeight: .infinity)
        // iPad has room to spare, so the whole tour reads a size larger there.
        .dynamicTypeSize(isRegular ? max(dynamicTypeSize, .xxLarge) : dynamicTypeSize)

        PageDots(count: steps.count, page: steps.firstIndex(of: page) ?? 0)
          .padding(.bottom, 14)
        Group {
          if canContinue {
            Button(action: advance) {
              Text(buttonTitle)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .buttonStyle(.dipwisePrimary)
            .tint(Palette.buy)
          } else {
            // Not ready yet: a dark pill saying what's needed.
            Text(buttonTitle)
              .font(.headline)
              .foregroundStyle(.white.opacity(0.9))
              .frame(maxWidth: .infinity)
              // The same height as the ready button: its 8 points plus the style's own 10, on each side.
              .padding(.vertical, 18)
              // Solid navy like every card in the intro, so nothing on a page is see-through.
              .background(Brand.nightMiddle, in: .capsule)
              .overlay(Capsule().strokeBorder(.white.opacity(0.12), lineWidth: 1))
              .accessibilityAddTraits(.isButton)
              .accessibilityHint("Not available yet")
          }
        }
        .phaseAnimator([1.0, 1.06, 1.0], trigger: model.missionCelebration) { view, scale in
          view.scaleEffect(scale)
        } animation: { _ in .spring(duration: 0.3, bounce: 0.5) }
        .padding(.horizontal, 28)
        .padding(.bottom, 8)
        .frame(maxWidth: 520)
        .sensoryFeedback(.impact(weight: .light), trigger: page)
      }
    }
    #if os(iOS)
    // The keyboard (for the name) slides over the bottom instead of pushing the whole step up: the title, the field
    // and Dippy stay exactly where they were.
    .ignoresSafeArea(.keyboard, edges: .bottom)
    #endif
    .sensoryFeedback(.success, trigger: model.missionCelebration)
    .onChange(of: model.missionCelebration) { OwlCue.shared.play(.dance) }
    .foregroundStyle(.white)
    .environment(\.colorScheme, .dark)
    .task {
      await model.loadQuotes()
      // Development only: opening straight on the zone or promise step needs a stock picked and a zone drawn.
      if [4, 8, 13].contains(page), model.zoneUpper == 0 {
        if model.selected.isEmpty, let first = model.previewSymbols.first { model.selected = [first] }
        model.prepareZone()
      }
      #if DEBUG
      // `-promiseMade` opens the promise step with the promise already made, to check the plan coming together.
      if page == 13 {
        if model.styles.isEmpty { model.styles = [.dips] }
        if ProcessInfo.processInfo.arguments.contains("-promiseMade") { model.promised = true }
      }
      #endif
    }
    // Welcome back: someone who reinstalled gets their stocks from iCloud and goes straight to Home, not through
    // the intro again. Only before the intro adds its own stocks, which happens on the last page.
    .onChange(of: existingHoldings.count) { old, new in
      if old == 0, new > 0, page != 9, !showsPaywall { onFinish() }
    }
    .dipwiseSheet(isPresented: $showsPaywall, onDismiss: {
      SnapshotPublisher.publish(context: modelContext)
      // Bought Pro: the welcome screen already offered signing in. Didn't buy: offer it once now, so their stocks can
      // follow them to other devices, then into the app either way.
      if subscription.isPro || AccountStore.shared.account != nil {
        onFinish()
      } else {
        withAnimation(.smooth) { showsAccount = true }
      }
    }) {
      PaywallView(introNote: model.proNote)
    }
    .overlay {
      // Didn't buy Pro and isn't signed in: one last page, in the same world, offering sign-in.
      if showsAccount {
        AccountFinale(step: 1 / Double(max(steps.count - 1, 1)), onFinish: onFinish)
          .transition(.opacity)
      }
    }
  }

  private var topBar: some View {
    HStack(spacing: 14) {
      Button("Back", systemImage: "chevron.backward") {
        withAnimation(.easeInOut(duration: 0.35)) { move(by: -1) }
      }
      .labelStyle(.iconOnly)
      .font(.body.weight(.semibold))
      .buttonStyle(.glass)
      .buttonBorderShape(.circle)
      .controlSize(Self.barControlSize)
      .opacity(page != 0 && page != 9 ? 1 : 0)
      .disabled(page == 0 || page == 9)
      .accessibilityHidden(page == 0 || page == 9)
      Spacer()
      Button("Skip") { finishOrOfferPro() }
        .font(.subheadline.weight(.semibold))
        .buttonStyle(.glass)
        .controlSize(Self.barControlSize)
        .opacity(page != 9 ? 1 : 0)
        .disabled(page == 9)
        .accessibilityHidden(page == 9)
    }
    .padding(.horizontal, 20)
    // A display whose status bar sits on the side has almost no top inset; keep the buttons off its edge.
    .padding(.top, topInset < 30 ? 30 - topInset + 12 : 8)
  }

  /// The Mac's large controls are small next to the intro's big type; there the bar takes the extra-large size.
  private static var barControlSize: ControlSize {
    #if os(macOS)
    .extraLarge
    #else
    .large
    #endif
  }

  private func advance() {
    switch page {
    case 8:
      Task {
        await NotificationManager.requestAuthorization()
        withAnimation(.easeInOut(duration: 0.35)) { move(by: 1) }
        celebration += 1
      }
      return
    case 9:
      let created = model.commit(context: modelContext, quoteStore: quoteStore, isPro: subscription.isPro)
      for alert in created {
        Task { await flock.share(alert) }
      }
      progress.record(.onboarding)
      SnapshotPublisher.publish(context: modelContext)
      // Straight to Pro, with no account first: the plan is ready, and that's the moment people decide.
      // Signing in comes later, after buying or from Settings. Someone who already has Pro is never sold it again.
      finishOrOfferPro()
      return
    default: break
    }
    if page == 2 { model.prepareZone() }
    if page == 11 { model.saveName() }
    withAnimation(.easeInOut(duration: 0.35)) { move(by: 1) }
  }

  /// The end of the intro: the Pro offer for people without it; people who already have Pro go on to the last step
  /// (sign-in, if they aren't signed in) or straight into the app.
  private func finishOrOfferPro() {
    guard subscription.isPro else {
      showsPaywall = true
      return
    }
    SnapshotPublisher.publish(context: modelContext)
    if AccountStore.shared.account != nil {
      onFinish()
    } else {
      withAnimation(.smooth) { showsAccount = true }
    }
  }
}

// MARK: - Steps

extension View {
  /// Centers a step on screen at its natural size, on the same stage as every other step. Nothing is ever scaled
  /// down, so text keeps its Dynamic Type size; at very large text sizes the step scrolls instead.
  fileprivate func fitsScreen() -> some View {
    modifier(FitsScreen())
  }
}

private struct FitsScreen: ViewModifier {
  @Environment(\.dynamicTypeSize) private var typeSize

  func body(content: Content) -> some View {
    GeometryReader { geometry in
      Group {
        // The step fits the screen as it is. Only at accessibility text sizes, where nothing could fit, it scrolls.
        if typeSize.isAccessibilitySize {
          ScrollView {
            content
              .frame(width: geometry.size.width)
              .frame(minHeight: geometry.size.height)
          }
          .scrollIndicators(.hidden)
        } else {
          content
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
      }
      .environment(\.introSpace, geometry.size)
      // Every step's hero gets the same stage: what's left under the headline, the same on every page.
      .environment(\.onboardingStage, CGSize(width: min(geometry.size.width - 48, 520),
                                              height: min(max(geometry.size.height - (geometry.size.height < 600 ? 210 : 280), 150), 480)))
    }
  }
}

extension EnvironmentValues {
  /// The size every intro step's hero fills.
  @Entry var onboardingStage = CGSize(width: 340, height: 400)
  /// The whole room a step has, so it can leave things out rather than scroll.
  @Entry var introSpace = CGSize(width: 390, height: 700)
}

extension CGSize {
  /// A short screen, like iPhone Duo's outer display or an iPhone SE: tighter headlines, smaller Dippy.
  var isCompactIntro: Bool { height < 600 }
}

/// Dippy at one size on every step of the intro that stars him.
enum StepOwl {
  static let size = CGSize(width: 150, height: 172)
}

/// Scales a device, drawn at its real size in points, to fill the intro's stage, the same way for every device.
struct FitsStage: ViewModifier {
  var natural: CGSize
  @Environment(\.onboardingStage) private var stage

  func body(content: Content) -> some View {
    let scale = min(stage.width / natural.width, stage.height / natural.height)
    content
      .frame(width: natural.width, height: natural.height)
      .scaleEffect(scale)
      .frame(width: natural.width * scale, height: natural.height * scale)
  }
}

/// A step's headline exactly like the App Store images: big, heavy, rounded, white, with *starred* words in mint.
struct StepTitle: View {
  var title: LocalizedStringResource
  var message: LocalizedStringResource?
  @Environment(\.introSpace) private var space

  private var headline: Text {
    let parts = String(localized: title).components(separatedBy: "*")
    var styled = AttributedString()
    for (offset, part) in parts.enumerated() {
      var piece = AttributedString(part)
      piece.foregroundColor = offset % 2 == 1 ? Brand.mint : .white
      styled += piece
    }
    return Text(styled)
  }

  /// The intro's type. The Mac has no Dynamic Type and sets its title styles small, so there it's set larger, to the
  /// iPad's sizes, and the intro reads from across a desk as it does in the hand.
  private var titleFont: Font {
    #if os(macOS)
    .system(size: space.isCompactIntro ? 36 : 46, weight: .bold, design: .rounded)
    #else
    .system(space.isCompactIntro ? .title : .largeTitle, design: .rounded, weight: .bold)
    #endif
  }

  private var messageFont: Font {
    #if os(macOS)
    .system(size: space.isCompactIntro ? 18 : 22, weight: .semibold)
    #else
    space.isCompactIntro ? .body : .title3
    #endif
  }

  var body: some View {
    VStack(spacing: space.isCompactIntro ? 6 : 10) {
      headline
        .font(titleFont)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityAddTraits(.isHeader)
        .accessibilityLabel(String(localized: title).replacingOccurrences(of: "*", with: ""))
      if let message {
        Text(message)
          .font(messageFont)
          .foregroundStyle(.white.opacity(0.88))
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .padding(.horizontal, 24)
  }
}

/// The first screen: Dippy introduces himself and his job in one line, waving hello, with nothing to do but continue.
/// Tapping him still makes him react, as a little delight, not a chore.
private struct WelcomeStep: View {
  var model: OnboardingModel
  @Environment(\.introSpace) private var space

  /// Dippy fills the middle of the screen: as big as the room allows, never bigger than on a phone.
  private var owlHeight: CGFloat { min(250, max(120, space.height * 0.38)) }

  var body: some View {
    VStack(spacing: 0) {
      StepTitle(title: "Hi, I'm *Dippy.*", message: "I watch your stocks day and night and tell you the moment your price arrives.")
        .padding(.top, space.isCompactIntro ? 4 : 24)
      Spacer(minLength: 12)
      LivelyOwl(mood: .calm, greeting: .wave, greetingDelay: 0.8)
        .frame(width: owlHeight * StepOwl.size.width / StepOwl.size.height, height: owlHeight)
        .accessibilityLabel("Dippy the owl")
      Spacer(minLength: 12)
    }
  }
}

/// The little triangle under a speech bubble, pointing down at whoever's talking.
private struct BubbleTail: Shape {
  func path(in rect: CGRect) -> Path {
    Path { path in
      path.move(to: CGPoint(x: rect.minX, y: rect.minY))
      path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
      path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
      path.closeSubpath()
    }
  }
}

/// What the person came for, laid out like every other step: the headline (with their name, if they gave it), Dippy
/// answering each choice beside it, and one full-width row per answer, easy to read and to tap.
private struct StyleStep: View {
  @Bindable var model: OnboardingModel
  @Environment(\.introSpace) private var space
  @ScaledMetric(relativeTo: .headline) private var rowHeight: CGFloat = 58
  @State private var hops = 0

  private var title: LocalizedStringResource {
    model.trimmedName.isEmpty ? "What brings\nyou *here?*" : "What brings you\nhere, *\(model.trimmedName)?*"
  }

  var body: some View {
    VStack(spacing: space.isCompactIntro ? 10 : 16) {
      StepTitle(title: title)
        .padding(.top, space.isCompactIntro ? 4 : 24)
      HStack(alignment: .center, spacing: 10) {
        LivelyOwl(hopsOnTap: false, mood: .calm)
          .frame(width: 40, height: 46)
          .owlFlight(trigger: hops, height: 14)
          .accessibilityHidden(true)
        SpeechBubble(text: model.lastStyle.map { LocalizedStringKey($0.owlReply) } ?? "Choose all that apply")
          .animation(.snappy, value: model.lastStyle)
      }
      .padding(.horizontal, 24)

      VStack(spacing: 10) {
        ForEach(InvestorStyle.allCases) { style in
          let isSelected = model.styles.contains(style)
          Button {
            withAnimation(.snappy) { model.toggle(style: style) }
            if !isSelected { hops += 1 }
          } label: {
            HStack(spacing: 14) {
              Image(systemName: style.systemImage)
                .font(.body.weight(.semibold))
                .frame(width: 26)
              Text(style.title)
                .font(.headline)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
              Spacer(minLength: 8)
              Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .opacity(isSelected ? 1 : 0.45)
                .contentTransition(.symbolEffect(.replace))
            }
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: space.isCompactIntro ? rowHeight * 0.8 : rowHeight)
            .foregroundStyle(isSelected ? Brand.owlInk : .white)
            .background(isSelected ? AnyShapeStyle(Palette.buy) : AnyShapeStyle(Brand.nightMiddle), in: .rect(cornerRadius: 18))
            .overlay {
              RoundedRectangle(cornerRadius: 18).strokeBorder(.white.opacity(isSelected ? 0 : 0.12))
            }
            .contentShape(.rect(cornerRadius: 18))
          }
          .buttonStyle(.plain)
          .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
      }
      .padding(.horizontal, 20)

      if model.styles.contains(.other) {
        // One line with a Done key: the intro has no bar for a checkmark.
        TextField("What should Dippy help you with?", text: $model.otherGoal)
          .submitLabel(.done)
          .padding(16)
          .background(Brand.nightMiddle, in: .rect(cornerRadius: 16))
          .padding(.horizontal, 20)
          .transition(.move(edge: .top).combined(with: .opacity))
      }
      Spacer(minLength: 0)
    }
    .sensoryFeedback(.selection, trigger: model.styles)
  }
}

private struct PickStep: View {
  var model: OnboardingModel
  /// Tiles widen with the text size, so tickers and moves never get cut off.
  @ScaledMetric(relativeTo: .headline) private var tileWidth: CGFloat = 156
  @ScaledMetric(relativeTo: .headline) private var tileHeight: CGFloat = 64
  @Environment(\.introSpace) private var space

  /// As many stocks as fit under the headline, whole rows only, so the step never scrolls.
  private var shown: [String] {
    let columns = max(1, Int((space.width - 40 + 12) / (tileWidth + 12)))
    let headline: CGFloat = space.isCompactIntro ? 130 : 200
    let rows = max(2, Int((space.height - headline - 16) / (tileHeight + 12)))
    return Array(OnboardingModel.suggestions.prefix(columns * rows))
  }

  var body: some View {
    VStack(spacing: space.isCompactIntro ? 12 : 18) {
      StepTitle(title: "Which stocks\n*do you watch?*", message: "Pick up to five. You can add any stock later.")
        .padding(.top, space.isCompactIntro ? 4 : 16)
      LazyVGrid(columns: [GridItem(.adaptive(minimum: tileWidth), spacing: 12)], spacing: 12) {
        ForEach(shown, id: \.self) { symbol in
          let isSelected = model.selected.contains(symbol)
          let quote = model.quotes[symbol]
          Button {
            withAnimation(.bouncy) { model.toggle(symbol) }
          } label: {
            HStack(spacing: 10) {
              TickerBadge(symbol: symbol, size: 38)
              VStack(alignment: .leading, spacing: 2) {
                Text(symbol)
                  .font(.headline)
                  .lineLimit(1)
                  .dipwiseScale(0.5)
                if let quote {
                  // The day's move is never cut off: it keeps its full width and the ticker above it shrinks instead.
                  Text(quote.change, format: .percent.precision(.fractionLength(1)).sign(strategy: .always()))
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundStyle(quote.change >= 0 ? Brand.mint : Color(red: 1, green: 0.56, blue: 0.56))
                } else {
                  Text("—").font(.caption).foregroundStyle(.white.opacity(0.8))
                }
              }
              .layoutPriority(1)
              Spacer(minLength: 0)
              Image(systemName: isSelected ? "checkmark.circle.fill" : "plus.circle")
                .font(.body)
                .foregroundStyle(isSelected ? Palette.buy : .white.opacity(0.82))
            }
            .padding(12)
            .frame(minHeight: tileHeight)
            // Dark tiles, so names and moves read on the brightest daytime sky.
            .background(Brand.nightMiddle, in: .rect(cornerRadius: 16))
            .overlay {
              RoundedRectangle(cornerRadius: 16).strokeBorder(isSelected ? Brand.mint : .white.opacity(0.12), lineWidth: isSelected ? 2 : 1)
            }
            .scaleEffect(isSelected ? 1.03 : 1)
          }
          .buttonStyle(.plain)
          .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
      }
      .padding(.horizontal, 20)
      .sensoryFeedback(.selection, trigger: model.selected)
      Spacer(minLength: 0)
    }
  }
}

private struct ScrubStep: View {
  var model: OnboardingModel
  @State private var selectedIndex: Int?
  @State private var scrubs = 0

  var body: some View {
    let quote = model.focusQuote
    let series: (values: [Double], dates: [Date]) = quote?.recent(64) ?? ([], [])
    VStack(spacing: 22) {
      Spacer()
      MissionChip(text: "Slide along the chart until Dippy flies", isDone: model.completedMissions.contains("scrub"))
      VStack(alignment: .leading, spacing: 6) {
        if let selectedIndex, series.values.indices.contains(selectedIndex) {
          Text(series.dates.indices.contains(selectedIndex) ? series.dates[selectedIndex].formatted(date: .abbreviated, time: .omitted) : "")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Palette.buy)
          Text(quote?.formatted(series.values[selectedIndex]) ?? "")
            .lineLimit(1)
            .dipwiseScale(0.5)
            .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
        } else {
          Text("\(model.focusSymbol ?? "") · slide your finger along the chart")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white.opacity(0.8))
          Text(quote.map { $0.formatted($0.price) } ?? "")
            .lineLimit(1)
            .dipwiseScale(0.5)
            .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, 28)

      if series.values.count > 1 {
        InteractiveChart(values: series.values, dates: series.dates, gridColor: .white.opacity(0.08), owlSize: 56, owlMood: .calm, selectedIndex: $selectedIndex)
          .frame(height: 240)
          .padding(.horizontal, 20)
          .onChange(of: selectedIndex) { _, index in
            if index != nil { scrubs += 1 }
            if scrubs > 15 { model.complete("scrub") }
          }
      } else {
        ProgressView().tint(.white).frame(height: 240)
      }

      StepTitle(
        title: scrubs > 15 ? "You startled Dippy!" : "Glance, don't stare",
        message: scrubs > 15 ? "He always flies off to find the next dip. That's his job." : "Read any day's price at a touch. Get close to the owl and see what happens."
      )
      .animation(.smooth, value: scrubs > 15)
      Spacer()
    }
  }
}

private struct ZoneStep: View {
  @Bindable var model: OnboardingModel
  @Environment(\.introSpace) private var space
  @Environment(\.onboardingStage) private var stage

  var body: some View {
    let quote = model.focusQuote
    VStack(spacing: space.isCompactIntro ? 10 : 18) {
      StepTitle(title: "Tell me where\nyou'd *buy.*", message: "Drag the green handles to where you'd happily buy \(model.focusSymbol ?? "more").")
        .padding(.top, space.isCompactIntro ? 4 : 24)
      MissionChip(text: "Drag a green handle", isDone: model.completedMissions.contains("zone"), symbol: "hand.draw.fill")
      Spacer()
      if let quote {
        ZoneEditorChart(values: quote.recent(64).values, side: .buy, lower: $model.zoneLower, upper: $model.zoneUpper,
                        crowdZone: nil, format: { quote.formatted($0) },
                        showsCoachHand: !model.completedMissions.contains("zone"))
          // Leaves room for the zone and its odds below on short screens, like iPhone Duo's outer display.
          .frame(height: min(250, stage.height * (space.isCompactIntro ? 0.42 : 0.55)))
          .padding(.horizontal, 16)
          .padding(.vertical, 10)
          .background(Brand.nightMiddle, in: .rect(cornerRadius: 24))
          .padding(.horizontal, 16)
        VStack(spacing: 6) {
        VStack(spacing: 2) {
          Text("Your buy zone")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
          Text("\(quote.formatted(model.zoneLower)) – \(quote.formatted(model.zoneUpper))")
            .font(.title2.weight(.bold).monospacedDigit())
            .foregroundStyle(Brand.mint)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .contentTransition(.numericText())
        }
        .accessibilityElement(children: .combine)
        .onChange(of: model.zoneLower) { model.complete("zone") }
        .onChange(of: model.zoneUpper) { model.complete("zone") }
        if let odds = AlertOdds(rule: AlertRule(kind: .buyZone, lower: model.zoneLower, upper: model.zoneUpper), quote: quote) {
          Label("\(odds.monthChance.formatted(.percent.precision(.fractionLength(0)))) chance within 30 days", systemImage: "dice.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Palette.amber)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .contentTransition(.numericText())
            .animation(.snappy, value: odds.monthChance)
        }
        }
        // On a dark card, so the zone and its odds read on any sky.
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Brand.nightMiddle, in: .rect(cornerRadius: 24))
        // The same width and corners as the chart's card above it.
        .padding(.horizontal, 16)
      }
      Spacer()
    }
  }
}

private struct FlockStep: View {
  @Bindable var model: OnboardingModel
  @Environment(\.introSpace) private var space
  @AppStorage(AlertSettings.shareWithFlockKey) private var sharesWithFlock = false
  @State private var flights = 0

  private var votes: FlockVotes {
    FlockVotes(bullish: 612 + (model.vote == true ? 1 : 0), bearish: 288 + (model.vote == false ? 1 : 0))
  }

  var body: some View {
    VStack(spacing: 16) {
      StepTitle(title: "Is the crowd\n*scared or greedy?*", message: "Everyone here is anonymous. Vote, and see where the crowd would buy.")
      if !space.isCompactIntro {
      HStack(spacing: -12) {
        ForEach(0..<3) { index in
          LivelyOwl(hopsOnTap: false, mood: .calm)
            .frame(width: index == 1 ? 60 : 44, height: index == 1 ? 70 : 51)
            .owlFlight(trigger: flights, height: index == 1 ? 30 : 20)
            .zIndex(index == 1 ? 1 : 0)
        }
      }
      }

      MissionChip(text: "Vote with the flock", isDone: model.completedMissions.contains("flock"))
      VoteCard(symbol: model.focusSymbol ?? "NVDA", votes: votes, userVote: model.vote) { bullish in
        model.vote = bullish
        flights += 1
        model.complete("flock")
      }
      .padding(.horizontal, 20)
      // Sharing is the user's call, and this is where it's made: on by default, in plain view, one tap to turn off.
      // The same card as the vote above it: its fill, corners, padding and type.
      Toggle("Share anonymously with the flock", isOn: $sharesWithFlock)
        .font(.headline)
        .tint(Palette.buy)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
      .cardStyle()
      .padding(.horizontal, 20)
      .onAppear {
        if UserDefaults.standard.object(forKey: AlertSettings.shareWithFlockKey) == nil { sharesWithFlock = true }
      }
    }
    .padding(.vertical, 8)
  }
}

/// What to try on this step, in one quiet line under the title: a gesture symbol and the words, no button shape, so it
/// never looks like something to tap. When it's done the line turns mint with a check. The gesture itself is shown
/// right on the thing to touch by `CoachHand`.
struct MissionChip: View {
  var text: LocalizedStringKey
  var isDone: Bool
  var symbol = "hand.tap.fill"

  var body: some View {
    HStack(spacing: 7) {
      Image(systemName: isDone ? "checkmark.circle.fill" : symbol)
        .symbolEffect(.bounce, value: isDone)
      Text(isDone ? "Nice!" : text)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .contentTransition(.opacity)
    }
    .font(.subheadline.weight(.semibold))
    .foregroundStyle(isDone ? Brand.mint : .white.opacity(0.92))
    .shadow(color: .black.opacity(0.35), radius: 8, y: 1)
    .padding(.horizontal, 24)
    .frame(minHeight: 28)
    .animation(.bouncy, value: isDone)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(isDone ? Text("Done: \(Text(text))") : Text("Try it: \(Text(text))"))
  }
}

/// A hand showing the gesture on the very thing to touch, the way games and Apple's own setup teach: it taps, or drags
/// up and down, over and over until the person does it, then fades away. Never in the way of a touch; with Reduce
/// Motion it simply rests there.
struct CoachHand: View {
  enum Motion { case tap, drag }
  var motion: Motion
  var isActive: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private struct Pose {
    var offset: CGFloat = 0
    var scale: CGFloat = 1
    var ripple: CGFloat = 0
    var opacity: Double = 0
  }

  var body: some View {
    Group {
      if isActive {
        if reduceMotion {
          hand(Pose(opacity: 1))
        } else {
          hand(Pose()).hidden()
            .overlay {
              if motion == .tap { tapping } else { dragging }
            }
        }
      }
    }
    .transition(.opacity)
    .animation(.smooth, value: isActive)
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }

  private var tapping: some View {
    KeyframeAnimator(initialValue: Pose(), repeating: true) { pose in
      hand(pose)
    } keyframes: { _ in
      KeyframeTrack(\.opacity) {
        LinearKeyframe(1, duration: 0.3)
        LinearKeyframe(1, duration: 1.3)
        LinearKeyframe(0, duration: 0.3)
        LinearKeyframe(0, duration: 0.5)
      }
      KeyframeTrack(\.scale) {
        LinearKeyframe(1, duration: 0.5)
        SpringKeyframe(0.82, duration: 0.18)
        SpringKeyframe(1, duration: 0.3)
        SpringKeyframe(0.82, duration: 0.18)
        SpringKeyframe(1, duration: 0.3)
        LinearKeyframe(1, duration: 0.94)
      }
      KeyframeTrack(\.ripple) {
        LinearKeyframe(0, duration: 0.6)
        LinearKeyframe(1, duration: 0.5)
        LinearKeyframe(0, duration: 0.01)
        LinearKeyframe(1, duration: 0.5)
        LinearKeyframe(0, duration: 0.79)
      }
    }
  }

  private var dragging: some View {
    KeyframeAnimator(initialValue: Pose(), repeating: true) { pose in
      hand(pose)
    } keyframes: { _ in
      KeyframeTrack(\.opacity) {
        LinearKeyframe(1, duration: 0.3)
        LinearKeyframe(1, duration: 1.6)
        LinearKeyframe(0, duration: 0.3)
        LinearKeyframe(0, duration: 0.6)
      }
      KeyframeTrack(\.scale) {
        SpringKeyframe(0.88, duration: 0.3)
        LinearKeyframe(0.88, duration: 1.6)
        SpringKeyframe(1, duration: 0.3)
        LinearKeyframe(1, duration: 0.6)
      }
      KeyframeTrack(\.offset) {
        LinearKeyframe(0, duration: 0.3)
        CubicKeyframe(-46, duration: 0.8)
        CubicKeyframe(0, duration: 0.8)
        LinearKeyframe(0, duration: 0.9)
      }
    }
  }

  private func hand(_ pose: Pose) -> some View {
    ZStack(alignment: .topLeading) {
      Circle()
        .stroke(.white.opacity(0.8 * (1 - pose.ripple)), lineWidth: 2)
        .frame(width: 22 + 34 * pose.ripple, height: 22 + 34 * pose.ripple)
        .frame(width: 56, height: 56)
        .offset(x: -24, y: -24)
      Image(systemName: "hand.point.up.left.fill")
        .font(.system(size: 40))
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.35), radius: 8, y: 3)
        .scaleEffect(pose.scale, anchor: .topLeading)
    }
    .offset(y: pose.offset)
    .opacity(pose.opacity)
  }
}

/// The last step: how Owlfolio works, played out on the user's own first stock and the buy zone they just drew, in the
/// app's own pieces: the stock's card with its price on the zone track, the price sliding into the zone, and the alert
/// landing on top. The timeline beneath plays in step, a moment every few seconds, and then it all plays again.
private struct RevealStep: View {
  var model: OnboardingModel
  var streak: Int
  @Environment(\.introSpace) private var space
  @Environment(\.onboardingStage) private var stage
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  /// How far into the coming days the line has reached.
  @State private var revealed = 0.0
  /// True once the glide has actually reached the zone, for the words under the chart.
  @State private var arrived = false
  @State private var showsAlert = false

  private var symbol: String { model.focusSymbol ?? "NVDA" }
  private var quote: Quote? { model.focusQuote }
  private var price: Double { quote?.price ?? 120 }
  private var zone: ClosedRange<Double> {
    let lower = model.zoneLower > 0 ? model.zoneLower : price * 0.86
    let upper = model.zoneUpper > lower ? model.zoneUpper : price * 0.92
    return lower...upper
  }
  private var story: AllSetStory {
    AllSetStory(closes: quote?.recent(64).values ?? [], price: price, zone: zone)
  }
  private var isInside: Bool { arrived }
  private func format(_ value: Double) -> String { quote?.formatted(value) ?? value.formatted(.currency(code: "USD")) }

  /// Laid out like the step where the zone was set: the title, the same chart card, and one card under it.
  var body: some View {
    VStack(spacing: space.isCompactIntro ? 10 : 18) {
      StepTitle(title: model.trimmedName.isEmpty ? "You're *all set.*" : "You're *all set,* \(model.trimmedName).",
                message: "Dippy is watching \(symbol) for you. Here's what happens when it dips.")
        .padding(.top, space.isCompactIntro ? 4 : 24)
        // On a short screen, like iPhone Duo's outer display, the alert takes the title's place so the chart stays
        // seen: the title fades out as the solid alert lands, so no text ever shows under or around it.
        .opacity(showsAlert && space.isCompactIntro ? 0 : 1)
        .animation(.smooth, value: showsAlert)
        .overlay(alignment: .top) {
          if showsAlert && space.isCompactIntro { landingAlert }
        }
      Spacer(minLength: 0)
      AllSetChart(story: story, zone: zone, revealed: revealed, format: format)
        .frame(height: space.isCompactIntro ? max(150, stage.height * 0.4) : min(250, stage.height * 0.5))
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Brand.nightMiddle, in: .rect(cornerRadius: 24))
        .overlay(alignment: .top) {
          if showsAlert && !space.isCompactIntro { landingAlert }
        }
        .padding(.horizontal, 16)
      watchingCard
        .padding(.horizontal, 16)
      Spacer(minLength: 0)
    }
    .frame(maxWidth: 560)
    .accessibilityElement(children: .combine)
    .task(id: story) { await play() }
  }

  private var landingAlert: some View {
    alert
      .padding(.horizontal, 10)
      .padding(.top, 10)
      .transition(.move(edge: .top).combined(with: .opacity))
  }

  /// What Dippy is doing, in the same dark card as the zone under the chart where it was set.
  private var watchingCard: some View {
    HStack(spacing: 14) {
      TickerBadge(symbol: symbol, size: 44)
      VStack(alignment: .leading, spacing: 2) {
        Text("\(format(zone.lowerBound)) – \(format(zone.upperBound))")
          .font(.headline.monospacedDigit())
          .foregroundStyle(Brand.mint)
          .lineLimit(1)
          .minimumScaleFactor(0.7)
        Label(isInside ? "In your buy zone. Dippy tells you." : "Dippy checks every 15 minutes",
              systemImage: isInside ? "checkmark.circle.fill" : "clock.fill")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(isInside ? Brand.mint : .white.opacity(0.8))
          .lineLimit(2)
          .contentTransition(.opacity)
      }
      Spacer(minLength: 0)
      LivelyOwl(mood: isInside ? .celebrating : .calm)
        .frame(width: 36, height: 42)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .background(Brand.nightMiddle, in: .rect(cornerRadius: 24))
    .animation(.smooth(duration: 0.3), value: isInside)
    .accessibilityElement(children: .combine)
  }

  /// Plays the story once, at one even pace: a moment on the past, the coming days drawn steadily down into the
  /// zone (easing only at the very start and end, never rushing or crawling), a beat inside, and the alert landing,
  /// where it stays. Playing once, like Apple's setup screens, instead of rewinding and replaying, keeps the page calm
  /// while it's read. With Reduce Motion, the finished picture.
  private func play() async {
    let days = story.future.count
    revealed = 0
    arrived = false
    showsAlert = false
    if reduceMotion {
      revealed = Double(days)
      arrived = true
      showsAlert = true
      return
    }
    try? await Task.sleep(for: .seconds(0.9))
    if Task.isCancelled { return }
    let glide = 4.2
    withAnimation(.timingCurve(0.4, 0, 0.6, 1, duration: glide)) { revealed = Double(days) }
    try? await Task.sleep(for: .seconds(glide))
    if Task.isCancelled { return }
    withAnimation(.smooth) { arrived = true }
    try? await Task.sleep(for: .seconds(0.9))
    if Task.isCancelled { return }
    withAnimation(.smooth(duration: 0.7)) { showsAlert = true }
  }

  /// The alert as it lands on the Lock Screen.
  private var alert: some View {
    HStack(alignment: .top, spacing: 10) {
      Image(.appIconPreview)
        .resizable()
        .frame(width: 36, height: 36)
        .clipShape(.rect(cornerRadius: 9, style: .continuous))
      VStack(alignment: .leading, spacing: 2) {
        HStack {
          Text("\(symbol) entered your buy zone")
            .font(.system(size: 15, weight: .semibold))
            .lineLimit(1)
          Spacer(minLength: 4)
          Text("now")
            .font(.system(size: 13))
            .foregroundStyle(NotificationPlatter.secondary)
        }
        Text("Now \(format(story.future.last ?? zone.upperBound)), inside the range you picked. Time to decide.")
          .font(.system(size: 14))
          .lineLimit(2)
      }
    }
    .foregroundStyle(NotificationPlatter.ink)
    .padding(.horizontal, 14)
    .padding(.vertical, 12)
    .background(NotificationPlatter.fill, in: .rect(cornerRadius: 22, style: .continuous))
    .shadow(color: .black.opacity(0.3), radius: 16, y: 8)
    .environment(\.colorScheme, .light)
  }
}

struct SpeechBubble: View {
  var text: LocalizedStringKey

  var body: some View {
    Text(text)
      .font(.headline)
      .foregroundStyle(Brand.owlInk)
      .padding(.horizontal, 18)
      .padding(.vertical, 12)
      .background(.white, in: .rect(cornerRadius: 18))
      .id("\(text)")
      .transition(.scale(scale: 0.8).combined(with: .opacity))
  }
}

/// Where you are in the tour: a row of small dots, the current one a wider mint capsule.
private struct PageDots: View {
  var count: Int
  var page: Int

  var body: some View {
    HStack(spacing: 6) {
      ForEach(0..<count, id: \.self) { index in
        Capsule()
          .fill(index == page ? AnyShapeStyle(Brand.mint) : AnyShapeStyle(.white.opacity(index < page ? 0.75 : 0.42)))
          .frame(width: index == page ? 22 : 7, height: 7)
      }
    }
    .animation(.spring(duration: 0.45, bounce: 0.3), value: page)
    .accessibilityElement()
    .accessibilityLabel("Step \(page + 1) of \(count)")
  }
}

/// The intro's last page for people who didn't buy Pro: sign in to have the portfolio on every device, or carry on.
private struct AccountFinale: View {
  /// How far the sky moves from one step to the next.
  var step: Double
  var onFinish: () -> Void
  @State private var showsEmail = false
  /// Starts where the last step's sky was and moves on once, the way it does on every page before; a shorter move than
  /// a whole step, so the moon stays well up over the forest instead of setting.
  @State private var progress = 1.0
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    ZStack {
      IntroBackdrop(progress: progress)
      GeometryReader { geometry in
        VStack(spacing: 18) {
          StepTitle(title: "Your stocks\n*on every device.*",
                    message: "Always in sync, with nothing to set up.")
            .frame(maxWidth: 640)
            .padding(.top, geometry.size.isCompactIntro ? 8 : 40)
          // The same portfolio on every device, filling whatever room is left; left out on screens too short for it.
          if geometry.size.height > 560 {
            DeviceFamily()
              .frame(maxWidth: 620, maxHeight: .infinity)
              .padding(.horizontal, 20)
          } else {
            Spacer(minLength: 0)
          }
          VStack(spacing: 4) {
            SignInButtons(isOnDark: true, onSignedIn: onFinish)
            Button("Use Email Instead") { showsEmail = true }
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(Brand.mint)
              .frame(maxWidth: .infinity, minHeight: 44)
              .contentShape(.rect)
              .buttonStyle(.plain)
          }
          .frame(maxWidth: 380)
          .padding(.horizontal, 28)
          // The intro's own green button, the same as on every step before, saying plainly that it skips signing in.
          Button(action: onFinish) {
            Text("Not Now")
              .font(.headline)
              .frame(maxWidth: .infinity)
              .padding(.vertical, 8)
          }
          .buttonStyle(.dipwisePrimary)
          .tint(Palette.buy)
          .padding(.horizontal, 28)
          .padding(.bottom, 8)
          .frame(maxWidth: 520)
          Text("Sign in to add your name. It's optional.")
            .font(.footnote)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(.white.opacity(0.75))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
        }
        .environment(\.introSpace, geometry.size)
        .frame(width: geometry.size.width, height: geometry.size.height)
      }
    }
    .foregroundStyle(.white)
    .environment(\.colorScheme, .dark)
    .dipwiseSheet(isPresented: $showsEmail) { CreateAccountView(onDone: onFinish) }
    .onAppear {
      // The same glide as between any two steps, starting as the page comes in, then still.
      withAnimation(reduceMotion ? nil : .smooth(duration: 1.6)) { progress = 1 + step * 0.4 }
    }
  }
}
