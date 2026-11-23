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

  /// The steps people see, in order. "What brings you here?" and the chart warm-up are left out to keep the tour
  /// short; the Flock joins once it's live.
  /// The steps, in the order of the App Store images: meet Dippy, pick stocks, draw a zone, get the alert, the crowd,
  /// the Home Screen, and the promise. Every step fits the screen without scrolling.
  private var steps: [Int] { [0, 2, 4, 8] + (flock.isAvailable ? [5] : []) + [6, 9] }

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
    default: true
    }
  }

  private var buttonTitle: LocalizedStringKey {
    switch page {
    case 2: model.selected.isEmpty ? "Pick at least one" : (model.selected.count == 1 ? "Watch 1 stock" : "Watch \(model.selected.count) stocks")
    case 5: model.vote == nil ? "Cast your vote" : "Continue"
    case 8: "Allow Notifications"
    case 9: "Start Watching"
    default: "Continue"
    }
  }

  var body: some View {
    ZStack {
      // The day moves on with every step, as on the App Store page: sunrise at the welcome, the moon at the end.
      IntroBackdrop(progress: Double(steps.firstIndex(of: page) ?? steps.count - 1) / Double(max(steps.count - 1, 1)))
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.9), value: page)
      VStack(spacing: 0) {
        topBar
          .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { topInset = $0 }
        Group {
          switch page {
          case 0: WelcomeStep(model: model).fitsScreen()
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
              // The stock tiles' own dark glass, so the waiting button belongs to the page it's waiting on.
              .background(Brand.nightMiddle.opacity(0.62), in: .capsule)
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
    .sensoryFeedback(.success, trigger: model.missionCelebration)
    .onChange(of: model.missionCelebration) { OwlCue.shared.play(.dance) }
    .foregroundStyle(.white)
    .environment(\.colorScheme, .dark)
    .task {
      await model.loadQuotes()
      // Development only: opening straight on the zone step needs a stock picked.
      if page == 4, model.zoneUpper == 0 {
        if model.selected.isEmpty, let first = model.previewSymbols.first { model.selected = [first] }
        model.prepareZone()
      }
    }
    // Welcome back: someone who reinstalled gets their stocks from iCloud and goes straight to Home, not through
    // the intro again. Only before the intro adds its own stocks, which happens on the last page.
    .onChange(of: existingHoldings.count) { old, new in
      if old == 0, new > 0, page < 9, !showsPaywall { onFinish() }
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
      PaywallView()
    }
    .overlay {
      // Didn't buy Pro and isn't signed in: one last page, in the same world, offering sign-in.
      if showsAccount {
        AccountFinale(onFinish: onFinish)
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
      .opacity(page > 0 && page < 9 ? 1 : 0)
      .disabled(page == 0 || page >= 9)
      .accessibilityHidden(page == 0 || page >= 9)
      Spacer()
      Button("Skip") { showsPaywall = true }
        .font(.subheadline.weight(.semibold))
        .buttonStyle(.glass)
        .controlSize(Self.barControlSize)
        .opacity(page < 9 ? 1 : 0)
        .disabled(page >= 9)
        .accessibilityHidden(page >= 9)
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
      // Signing in comes later, after buying or from Settings.
      showsPaywall = true
      return
    default: break
    }
    if page == 2 { model.prepareZone() }
    withAnimation(.easeInOut(duration: 0.35)) { move(by: 1) }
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
    return parts.enumerated().reduce(Text("")) { result, part in
      result + Text(part.element).foregroundStyle(part.offset % 2 == 1 ? Brand.mint : .white)
    }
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
    space.isCompactIntro ? .body.weight(.semibold) : .title3.weight(.semibold)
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
          .foregroundStyle(.white)
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .padding(.horizontal, 24)
  }
}

private struct WelcomeStep: View {
  var model: OnboardingModel
  @Environment(\.introSpace) private var space
  @State private var taps = 0
  private let lines: [LocalizedStringKey] = [
    "Hoo! Tap me four times.",
    "I'm Dippy, your stock-watching owl.",
    "I watch your stocks day and night…",
    "…and tell you when it's time to act.",
    "Let's set me up in one minute!",
  ]

  /// Dippy fills the middle of the screen: as big as the room allows, never bigger than on a phone.
  private var owlHeight: CGFloat { min(240, max(120, space.height * 0.36)) }

  var body: some View {
    VStack(spacing: 0) {
      StepTitle(title: "Hi, I'm *Dippy.*", message: "Your stock-watching owl.")
        .padding(.top, space.isCompactIntro ? 4 : 24)
      Spacer(minLength: 12)
      // Dippy and what he says, as one: the bubble's tail points down at him.
      VStack(spacing: 4) {
        VStack(spacing: -1) {
          SpeechBubble(text: lines[min(taps, lines.count - 1)])
            .animation(.snappy, value: taps)
          BubbleTail()
            .fill(.white)
            .frame(width: 22, height: 12)
            .accessibilityHidden(true)
        }
        LivelyOwl(mood: .calm, greeting: .wave, greetingDelay: 0.8)
          .frame(width: owlHeight * StepOwl.size.width / StepOwl.size.height, height: owlHeight)
          .simultaneousGesture(TapGesture().onEnded {
            taps += 1
            if taps >= 4 { model.complete("welcome") }
          })
          .accessibilityLabel("Dippy the owl")
          .accessibilityAddTraits(.isButton)
          .overlay(alignment: .bottomTrailing) {
            CoachHand(motion: .tap, isActive: taps == 0)
              .offset(x: -owlHeight * 0.12, y: -owlHeight * 0.2)
          }
      }
      Spacer(minLength: 12)
      MissionChip(text: "Tap Dippy 4 times", isDone: model.completedMissions.contains("welcome"))
        .padding(.bottom, 12)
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

private struct StyleStep: View {
  @Bindable var model: OnboardingModel
  @State private var hops = 0

  var body: some View {
    VStack(spacing: 18) {
      VStack(spacing: 10) {
        LivelyOwl(hopsOnTap: false, mood: .calm)
          .frame(width: 74, height: 86)
          .owlFlight(trigger: hops, height: 18)
        SpeechBubble(text: model.lastStyle.map { LocalizedStringKey($0.owlReply) } ?? "What brings you here?")
          .animation(.snappy, value: model.lastStyle)
        Text("Choose all that apply")
          .font(.subheadline)
          .foregroundStyle(.white.opacity(0.8))
      }
      .padding(.top, 16)

      LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
        ForEach(InvestorStyle.allCases) { style in
          let isSelected = model.styles.contains(style)
          Button {
            withAnimation(.snappy) { model.toggle(style: style) }
            if !isSelected { hops += 1 }
          } label: {
            VStack(alignment: .leading, spacing: 10) {
              HStack {
                Image(systemName: style.systemImage)
                  .font(.title3)
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                  .font(.headline)
                  .opacity(isSelected ? 1 : 0.5)
              }
              Text(style.title)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
              Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
            .foregroundStyle(isSelected ? Brand.owlInk : .white)
            .background(isSelected ? AnyShapeStyle(Palette.buy) : AnyShapeStyle(.white.opacity(0.08)), in: .rect(cornerRadius: 18))
            .overlay {
              RoundedRectangle(cornerRadius: 18).strokeBorder(.white.opacity(isSelected ? 0 : 0.12))
            }
          }
          .buttonStyle(.plain)
          .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
      }

      if model.styles.contains(.other) {
        TextField("What should Dippy help you with?", text: $model.otherGoal, axis: .vertical)
          .lineLimit(1...3)
          .padding(16)
          .background(.white.opacity(0.1), in: .rect(cornerRadius: 16))
          .transition(.move(edge: .top).combined(with: .opacity))
      }
    }
    .padding(.horizontal, 24)
    .padding(.bottom, 12)
    .sensoryFeedback(.selection, trigger: model.styles)
  }
}

private struct PickStep: View {
  var model: OnboardingModel
  /// Tiles widen with the text size, so tickers and moves never get cut off.
  @ScaledMetric(relativeTo: .headline) private var tileWidth: CGFloat = 150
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
                  Text(quote.change, format: .percent.precision(.fractionLength(1)).sign(strategy: .always()))
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .lineLimit(1)
                    .foregroundStyle(quote.change >= 0 ? Brand.mint : Color(red: 1, green: 0.56, blue: 0.56))
                } else {
                  Text("—").font(.caption).foregroundStyle(.white.opacity(0.8))
                }
              }
              Spacer(minLength: 0)
              Image(systemName: isSelected ? "checkmark.circle.fill" : "plus.circle")
                .font(.title3)
                .foregroundStyle(isSelected ? Palette.buy : .white.opacity(0.82))
            }
            .padding(12)
            .frame(minHeight: tileHeight)
            // Dark tiles, so names and moves read on the brightest daytime sky.
            .background(Brand.nightMiddle.opacity(isSelected ? 0.82 : 0.62), in: .rect(cornerRadius: 16))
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
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  /// 0 checking, 1 the price reaches the zone, 2 the alert, 3 all done.
  @State private var phase = 0

  private var symbol: String { model.focusSymbol ?? "NVDA" }
  private var quote: Quote? { model.focusQuote }
  private var price: Double { quote?.price ?? 120 }
  private var zone: ClosedRange<Double> {
    let lower = model.zoneLower > 0 ? model.zoneLower : price * 0.86
    let upper = model.zoneUpper > lower ? model.zoneUpper : price * 0.92
    return lower...upper
  }
  /// Where the price stands at each moment: today's, then inside the zone from the moment it gets there.
  private var isAlreadyInZone: Bool { price <= zone.upperBound }
  /// Already in the zone: the price stays where it is. Otherwise it comes down to the zone's top edge, the moment the
  /// alert really fires.
  /// The picture always starts above the zone and comes down into it, the way an alert fires: the real recent prices
  /// when they all stay above it, otherwise the example walk, lifted clear of the zone.
  private var storyPrices: [Double] {
    if let values = quote?.recent(40).values, values.count > 8, values.allSatisfy({ $0 > zone.upperBound }) { return values }
    let start = isAlreadyInZone ? zone.upperBound * 1.06 : price
    let floor = zone.upperBound * 1.015
    return Self.examplePrices(start).map { max($0, floor) }
  }
  private var shownPrice: Double {
    guard phase >= 1, !isAlreadyInZone else { return price }
    return ZoneStoryChart.entryPrice(zone)
  }
  private func format(_ value: Double) -> String { quote?.formatted(value) ?? value.formatted(.currency(code: "USD")) }

  private let steps = [
    StoryStep(symbol: "clock.fill", title: "Dippy checks every 15 minutes", detail: "Day and night, while you get on with yours."),
    StoryStep(symbol: "arrow.down.to.line.compact", title: "The price reaches your plan", detail: "Your buy zone, your sell zone, or any alert you set."),
    StoryStep(symbol: "bell.badge.fill", title: "You get the alert", detail: "With your plan right in it, so you can decide."),
  ]

  var body: some View {
    VStack(spacing: space.isCompactIntro ? 10 : 16) {
      StepTitle(title: "You're *all set.*", message: "Here's how Owlfolio works.")
        .padding(.top, space.isCompactIntro ? 4 : 16)
      // Always the whole story on one screen, never scrolling: the full picture where there's room, then the
      // timeline's titles alone, then a smaller chart, as on iPhone Duo's short outer display.
      ViewThatFits(in: .vertical) {
        story(chartHeight: 130, details: true)
        story(chartHeight: 96, details: true)
        story(chartHeight: 110, details: false)
        story(chartHeight: 76, details: false)
      }
      .padding(.horizontal, 20)
      Spacer(minLength: 0)
    }
    .frame(maxWidth: 560)
    .task {
      await StoryTimeline.play(steps: steps.count, hold: .seconds(3.2), rest: .seconds(3.4), reduceMotion: reduceMotion) { step in
        withAnimation(step == 1 ? .smooth(duration: 1.8) : .spring(duration: 0.6, bounce: 0.25)) { phase = step }
      }
    }
  }

  private func story(chartHeight: CGFloat, details: Bool) -> some View {
    VStack(spacing: details ? 14 : 10) {
      planCard(chartHeight: chartHeight)
      StoryTimeline(steps: steps, phase: phase, showsDetails: details)
    }
  }

  /// The stock as the app shows it: logo, name and price, its recent prices with the buy zone drawn below, and the
  /// price carrying on down into the zone.
  private func planCard(chartHeight: CGFloat) -> some View {
    let inZone = phase >= 1
    return VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 12) {
        TickerBadge(symbol: symbol, size: 40)
        VStack(alignment: .leading, spacing: 2) {
          Text(symbol)
            .font(.headline)
          if let name = quote?.name, name != symbol, !name.isEmpty {
            Text(name)
              .font(.subheadline)
              .foregroundStyle(.white.opacity(0.75))
              .lineLimit(1)
          }
        }
        Spacer(minLength: 8)
        VStack(alignment: .trailing, spacing: 2) {
          Text(format(shownPrice))
            .font(.headline.monospacedDigit())
            .contentTransition(.numericText(value: shownPrice))
          Label(phase == 0 ? "Checking…" : "Checked just now", systemImage: "clock")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white.opacity(0.75))
            .contentTransition(.opacity)
            .symbolEffect(.pulse, isActive: phase == 0 && !reduceMotion)
            // Words swap quickly, even while the price slides slowly, so two labels never blur into each other.
            .transaction { $0.animation = .easeInOut(duration: 0.25) }
        }
      }
      ZoneStoryChart(values: storyPrices, zone: zone, progress: phase >= 1 ? 1 : 0)
        .frame(height: chartHeight)
        // Back to the start at once when the story begins again, rather than the line rolling back up.
        .transaction { if phase == 0 { $0.animation = nil } }
      HStack(spacing: 6) {
        Image(systemName: inZone ? "checkmark.circle.fill" : "arrow.down.to.line.compact")
        Text(inZone ? "In your buy zone" : "Buy between \(format(zone.lowerBound)) and \(format(zone.upperBound))")
          .lineLimit(1)
          .minimumScaleFactor(0.8)
          .contentTransition(.opacity)
      }
      .transaction { $0.animation = .easeInOut(duration: 0.25) }
      .font(.subheadline.weight(.semibold))
      .foregroundStyle(Brand.mint)
    }
    .padding(16)
    .background(Brand.nightMiddle, in: .rect(cornerRadius: 24, style: .continuous))
    .overlay(alignment: .top) {
      if phase == 2 {
        alert
          .padding(.horizontal, 10)
          .padding(.top, 8)
          .transition(.move(edge: .top).combined(with: .opacity))
      }
    }
    // An illustration: its labels stop growing past the largest standard size, so the picture always fits; the
    // timeline below carries the full text size, and VoiceOver reads the whole example.
    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text("How it works: \(symbol) comes down into your buy zone and Dippy sends you an alert."))
  }

  /// Two months of prices with the small daily ups and downs real ones have, ending on today's, for when the real ones
  /// haven't loaded. Always the same, so the picture never jumps.
  private static func examplePrices(_ price: Double) -> [Double] {
    var seed: UInt64 = 42
    var value = 1.08
    var prices: [Double] = []
    for index in 0..<40 {
      seed = seed &* 6364136223846793005 &+ 1442695040888963407
      let noise = Double(seed >> 33) / Double(UInt32.max >> 1) - 1
      value += noise * 0.014 + 0.004 * sin(Double(index) / 5) - 0.002
      prices.append(value)
    }
    let last = prices.last ?? 1
    return prices.map { price * $0 / last }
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
        Text("Now \(format(shownPrice)), inside the range you picked. Time to decide.")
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

private struct SpeechBubble: View {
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
  var onFinish: () -> Void
  @State private var showsEmail = false

  var body: some View {
    ZStack {
      IntroBackdrop()
      GeometryReader { geometry in
        VStack(spacing: 18) {
          StepTitle(title: "Your stocks\n*on every device.*",
                    message: "They sync through your iCloud to your iPhone, iPad, Mac and Apple Watch, nothing to set up. Sign in to make Owlfolio yours, with your name.")
            .padding(.top, geometry.size.isCompactIntro ? 8 : 40)
          Spacer(minLength: 0)
          if geometry.size.height > 720 {
            LivelyOwl(mood: .calm, greeting: .wave, greetingDelay: 0.4)
              .frame(width: StepOwl.size.width, height: StepOwl.size.height)
          }
          Spacer(minLength: 0)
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
          Text("Optional. Your stocks sync through iCloud either way.")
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
  }
}
