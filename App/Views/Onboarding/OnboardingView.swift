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
            // Not ready yet: a solid navy pill whose words read on any sky, saying what's needed.
            Text(buttonTitle)
              .font(.headline)
              .foregroundStyle(.white.opacity(0.9))
              .frame(maxWidth: .infinity)
              // The same height as the ready button: its 8 points plus the style's own 10, on each side.
              .padding(.vertical, 18)
              .background(Brand.nightMiddle.opacity(0.85), in: .capsule)
              .overlay(Capsule().strokeBorder(.white.opacity(0.2), lineWidth: 1))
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
      .controlSize(.large)
      .opacity(page > 0 && page < 9 ? 1 : 0)
      .disabled(page == 0 || page >= 9)
      .accessibilityHidden(page == 0 || page >= 9)
      Spacer()
      Button("Skip") { showsPaywall = true }
        .font(.subheadline.weight(.semibold))
        .buttonStyle(.glass)
        .controlSize(.large)
        .opacity(page < 9 ? 1 : 0)
        .disabled(page >= 9)
        .accessibilityHidden(page >= 9)
    }
    .padding(.horizontal, 20)
    // A display whose status bar sits on the side has almost no top inset; keep the buttons off its edge.
    .padding(.top, topInset < 30 ? 30 - topInset + 12 : 8)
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

  var body: some View {
    VStack(spacing: space.isCompactIntro ? 6 : 10) {
      headline
        .font(.system(space.isCompactIntro ? .title : .largeTitle, design: .rounded, weight: .bold))
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityAddTraits(.isHeader)
        .accessibilityLabel(String(localized: title).replacingOccurrences(of: "*", with: ""))
      if let message {
        Text(message)
          .font(space.isCompactIntro ? .body.weight(.semibold) : .title3.weight(.semibold))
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
      MissionChip(text: "Drag a green handle", isDone: model.completedMissions.contains("zone"))
      Spacer()
      if let quote {
        ZoneEditorChart(values: quote.recent(64).values, side: .buy, lower: $model.zoneLower, upper: $model.zoneUpper,
                        crowdZone: nil, format: { quote.formatted($0) })
          // Leaves room for the zone and its odds below on short screens, like iPhone Duo's outer display.
          .frame(height: min(250, stage.height * (space.isCompactIntro ? 0.42 : 0.55)))
          .padding(.horizontal, 16)
          .padding(.vertical, 10)
          .background(Brand.nightMiddle.opacity(0.9), in: .rect(cornerRadius: 24))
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
        .background(Brand.nightMiddle.opacity(0.9), in: .rect(cornerRadius: 24))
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

/// A gentle hint that teaches a feature by doing it; it turns mint with a check when done. Liquid Glass, so it takes
/// on the sky behind it at every step instead of sitting on it as a dark block. Pictures rendered off screen
/// (`isGlass: false`) draw the same capsule in the night's navy, since glass needs a live window.
struct MissionChip: View {
  var text: LocalizedStringKey
  var isDone: Bool
  var isGlass = true

  var body: some View {
    let label = Label {
      Text(isDone ? "Nice!" : "Try it: \(Text(text))")
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    } icon: {
      Image(systemName: isDone ? "checkmark.circle.fill" : "hand.tap.fill")
        .symbolEffect(.bounce, value: isDone)
    }
      .font(.subheadline.weight(.semibold))
      .foregroundStyle(isDone ? Brand.owlInk : .white)
      .labelStyle(MissionLabelStyle(isDone: isDone))
      .padding(.horizontal, 18)
      .padding(.vertical, 11)
      .frame(minHeight: 44)
    Group {
      if isGlass {
        label
          .glassEffect(isDone ? .regular.tint(Brand.mint) : .regular.tint(Brand.nightMiddle.opacity(0.32)), in: .capsule)
      } else {
        label
          .background(isDone ? AnyShapeStyle(Brand.mint) : AnyShapeStyle(Brand.nightMiddle.opacity(0.78)), in: .capsule)
          .overlay(Capsule().strokeBorder(.white.opacity(isDone ? 0 : 0.14), lineWidth: 1))
      }
    }
      .padding(.horizontal, 24)
      .animation(.bouncy, value: isDone)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(isDone ? Text("Done: \(Text(text))") : Text("Try it: \(Text(text))"))
  }
}

private struct MissionLabelStyle: LabelStyle {
  var isDone: Bool
  func makeBody(configuration: Configuration) -> some View {
    HStack(spacing: 8) {
      configuration.icon.foregroundStyle(isDone ? Brand.owlInk : Brand.mint)
      configuration.title
    }
  }
}

/// The last step: how Owlfolio works, played out once on the user's own first stock. Dippy checks the price, the price
/// dips into the buy zone, the alert lands. Each step lights up as it happens; tap to watch it again.
private struct RevealStep: View {
  var model: OnboardingModel
  var streak: Int
  @Environment(\.introSpace) private var space
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  /// 0 checking, 1 dipping into the zone, 2 the alert, 3 done.
  @State private var phase = 0
  @State private var progress = 0.0
  @State private var runs = 0

  private var symbol: String { model.focusSymbol ?? "NVDA" }

  private var steps: [(String, LocalizedStringKey, LocalizedStringKey)] {
    [("clock.fill", "Dippy checks every 15 minutes", "Day and night, while you get on with yours."),
     ("arrow.down.to.line.compact", "The price reaches your plan", "Your buy zone, your sell zone, or a smart alert."),
     ("bell.badge.fill", "You get the alert", "With your plan right in it, so you can decide.")]
  }

  var body: some View {
    VStack(spacing: space.isCompactIntro ? 12 : 18) {
      StepTitle(title: "You're *all set.*", message: "Here's how Owlfolio works.")
        .padding(.top, space.isCompactIntro ? 4 : 16)

      demo
        .padding(.horizontal, 20)

      timeline
        .padding(.horizontal, 20)
      Spacer(minLength: 0)
    }
    .animation(.smooth(duration: 0.45), value: phase)
    .task(id: runs) { await play() }
  }

  /// The three moments as a timeline: each stop lights up mint as it happens, the line between them fills in, and the
  /// moment happening now says so. It plays again and again, in step with the card above.
  private var timeline: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(steps.indices, id: \.self) { index in
        let isReached = phase >= index
        let isNow = phase == index
        HStack(alignment: .top, spacing: 14) {
          VStack(spacing: 0) {
            Image(systemName: steps[index].0)
              .font(.subheadline.weight(.bold))
              .foregroundStyle(isReached ? Brand.owlInk : .white.opacity(0.75))
              .frame(width: 34, height: 34)
              .background(isReached ? AnyShapeStyle(Brand.mint) : AnyShapeStyle(.white.opacity(0.12)), in: .circle)
              .overlay {
                Circle()
                  .stroke(Brand.mint.opacity(isNow ? 0.45 : 0), lineWidth: 6)
                  .scaleEffect(isNow ? 1.25 : 1)
              }
              .accessibilityHidden(true)
            if index < steps.count - 1 {
              ZStack(alignment: .top) {
                Capsule().fill(.white.opacity(0.16))
                Capsule().fill(Brand.mint)
                  .scaleEffect(x: 1, y: phase > index ? 1 : 0, anchor: .top)
              }
              .frame(width: 3)
              .frame(minHeight: 14, maxHeight: .infinity)
              .padding(.vertical, 4)
            }
          }
          VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
              Text(steps[index].1)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
              Spacer(minLength: 0)
              if isNow && phase < 3 {
                Text("Now")
                  .font(.caption2.weight(.heavy))
                  .foregroundStyle(Brand.owlInk)
                  .padding(.horizontal, 8)
                  .padding(.vertical, 3)
                  .background(Brand.mint, in: .capsule)
                  .transition(.scale.combined(with: .opacity))
              }
            }
            Text(steps[index].2)
              .font(.footnote)
              .foregroundStyle(.white.opacity(0.8))
              .fixedSize(horizontal: false, vertical: true)
          }
          .padding(.top, 6)
          .padding(.bottom, index < steps.count - 1 ? 14 : 0)
        }
        .fixedSize(horizontal: false, vertical: true)
        .opacity(isReached ? 1 : 0.6)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isReached ? Text("Done") : Text(""))
      }
    }
    .padding(18)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Brand.nightMiddle.opacity(0.9), in: .rect(cornerRadius: 22))
  }

  /// The price line, the buy zone, and the alert, on one small card. Tap it to watch again.
  private var demo: some View {
    let zoneTop = 0.68, zoneBottom = 0.86
    return ZStack(alignment: .top) {
      Canvas { context, size in
        let band = CGRect(x: 0, y: size.height * zoneTop, width: size.width, height: size.height * (zoneBottom - zoneTop))
        context.fill(Path(roundedRect: band, cornerRadius: 6), with: .color(Brand.mint.opacity(0.18)))
        context.stroke(Path { $0.move(to: CGPoint(x: 0, y: band.minY)); $0.addLine(to: CGPoint(x: size.width, y: band.minY)) },
                       with: .color(Brand.mint.opacity(0.6)), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
        // A gently falling price that ends inside the zone.
        let points = (0...60).map { step -> CGPoint in
          let t = Double(step) / 60
          let y = 0.22 + 0.55 * t * t + 0.06 * sin(t * 14)
          return CGPoint(x: size.width * t, y: size.height * y)
        }
        let shown = max(1, Int(Double(points.count - 1) * progress))
        var line = Path()
        line.addLines(Array(points.prefix(shown + 1)))
        context.stroke(line, with: .color(.white), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        let dot = points[shown]
        context.fill(Path(ellipseIn: CGRect(x: dot.x - 6, y: dot.y - 6, width: 12, height: 12)),
                     with: .color(phase >= 1 ? Brand.mint : .white))
      }
      .accessibilityHidden(true)
      HStack {
        Label("Buy zone", systemImage: "arrow.down.to.line.compact")
          .font(.caption.weight(.bold))
          .foregroundStyle(Brand.mint)
        Spacer()
        Label(phase == 0 ? "Checking…" : "Checked just now", systemImage: "clock")
          .font(.caption.weight(.semibold))
          .foregroundStyle(.white.opacity(0.8))
          .contentTransition(.opacity)
      }
      .padding(.horizontal, 14)
      .padding(.top, 10)
      if phase >= 2 {
        alert
          .padding(10)
          .transition(.move(edge: .top).combined(with: .opacity))
      }
    }
    .frame(height: space.isCompactIntro ? 150 : 190)
    // An illustration: its labels stop growing past the largest standard size, so the picture always fits; the
    // steps below carry the full text size, and VoiceOver reads the whole example.
    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    .background(Brand.nightMiddle.opacity(0.9), in: .rect(cornerRadius: 22))
    .clipShape(.rect(cornerRadius: 22))
    .contentShape(.rect(cornerRadius: 22))
    .onTapGesture { runs += 1 }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text("How it works: \(symbol) dips into your buy zone and Dippy sends you an alert."))
    .accessibilityAddTraits(.isButton)
    .accessibilityHint("Plays the example again")
    .accessibilityAction { runs += 1 }
  }

  private var alert: some View {
    HStack(alignment: .top, spacing: 10) {
      Image(.appIconPreview)
        .resizable()
        .frame(width: 32, height: 32)
        .clipShape(.rect(cornerRadius: 8, style: .continuous))
      VStack(alignment: .leading, spacing: 1) {
        HStack {
          Text("\(symbol) entered your buy zone")
            .font(.system(size: 14, weight: .semibold))
            .lineLimit(1)
          Spacer(minLength: 4)
          Text("now")
            .font(.system(size: 12))
            .foregroundStyle(NotificationPlatter.secondary)
        }
        Text("Inside the range you picked. Time to decide.")
          .font(.system(size: 13))
          .lineLimit(2)
      }
    }
    .foregroundStyle(NotificationPlatter.ink)
    .padding(.horizontal, 12)
    .padding(.vertical, 10)
    .background(NotificationPlatter.fill, in: .rect(cornerRadius: 18, style: .continuous))
    .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
    .environment(\.colorScheme, .light)
  }

  /// Plays the example, then again after a short pause, for as long as the step is on screen.
  private func play() async {
    if reduceMotion {
      progress = 1
      phase = 3
      return
    }
    while !Task.isCancelled {
      withAnimation(.smooth(duration: 0.4)) {
        phase = 0
        progress = 0
      }
      try? await Task.sleep(for: .seconds(0.8))
      // The line draws itself, frame by frame; it reaches the zone about two thirds of the way.
      for frame in 1...60 {
        guard !Task.isCancelled else { return }
        progress = Double(frame) / 60
        if frame == 42 { phase = 1 }
        try? await Task.sleep(for: .milliseconds(36))
      }
      try? await Task.sleep(for: .seconds(0.3))
      withAnimation(.spring(duration: 0.5, bounce: 0.25)) { phase = 2 }
      try? await Task.sleep(for: .seconds(1.8))
      phase = 3
      try? await Task.sleep(for: .seconds(2.6))
    }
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
          Button(action: onFinish) {
            Text("Continue")
              .font(.headline)
              .frame(maxWidth: .infinity)
              .padding(.vertical, 8)
          }
          // The intro's own green button, the same as on every step before.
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
