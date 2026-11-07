import SwiftUI

/// Right after "You're Pro": the same Pro on every Apple device, one device at a time, drawn with the same real
/// devices and live screens as the intro and the App Store, then an optional sign-in.
struct ProEverywhereView: View {
  var onDone: () -> Void
  @State private var page = Self.startPage
  @State private var shown = false
  /// The same sample stocks the intro shows, for the devices' screens.
  @State private var model = OnboardingModel()
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private let pages = EcosystemPage.allCases

  /// Development only: `-proPage 2` opens on that device, for checking each page.
  private static var startPage: Int {
    #if DEBUG
    let arguments = ProcessInfo.processInfo.arguments
    if let index = arguments.firstIndex(of: "-proPage"), arguments.indices.contains(index + 1), let page = Int(arguments[index + 1]) { return page }
    #endif
    return 0
  }

  var body: some View {
    VStack(spacing: 0) {
      Text("Pro, everywhere you are")
        .font(.title.bold())
        .multilineTextAlignment(.center)
        .padding(.top, 56)
      Text("Same plans, same alerts, same Dippy. Bought once, on every device with your Apple Account.")
        .font(.subheadline)
        .foregroundStyle(.white.opacity(0.82))
        .multilineTextAlignment(.center)
        .padding(.horizontal, 32)
        .padding(.top, 8)

      GeometryReader { geometry in
        TabView(selection: $page) {
          ForEach(pages) { item in
            EcosystemCard(page: item, isShown: shown && page == item.rawValue, model: model)
              .tag(item.rawValue)
              .padding(.horizontal, 24)
          }
        }
        #if os(iOS)
        .tabViewStyle(.page(indexDisplayMode: .never))
        #endif
        // The same stage as the intro: every device fills the same space.
        .environment(\.onboardingStage, CGSize(width: min(geometry.size.width - 48, 520), height: max(geometry.size.height - 150, 220)))
      }
      .frame(maxHeight: .infinity)

      HStack(spacing: 6) {
        ForEach(pages) { item in
          Capsule()
            .fill(item.rawValue == page ? AnyShapeStyle(Brand.mint) : AnyShapeStyle(.white.opacity(0.3)))
            .frame(width: item.rawValue == page ? 22 : 8, height: 8)
            .frame(height: 30)
            .contentShape(.rect)
            .onTapGesture { withAnimation(.smooth) { page = item.rawValue } }
            .accessibilityLabel(item.title)
            .accessibilityAddTraits(item.rawValue == page ? [.isButton, .isSelected] : .isButton)
        }
      }
      .padding(.bottom, 8)

      if page == pages.count - 1 {
        VStack(spacing: 10) {
          if AccountStore.shared.account == nil {
            SignInButtons(isOnDark: true)
              .frame(maxWidth: 360)
            Text("Optional. Pro already follows your Apple Account.")
              .font(.caption)
              .foregroundStyle(.white.opacity(0.7))
          }
        }
        .padding(.horizontal, 24)
        .transition(.opacity)
      }

      Button {
        if page < pages.count - 1 {
          withAnimation(.smooth) { page += 1 }
        } else {
          onDone()
        }
      } label: {
        Text(page < pages.count - 1 ? "Next" : "Start Using Pro")
          .font(.headline)
          .foregroundStyle(Palette.onTint)
          .frame(maxWidth: 516, minHeight: 54)
          .background(Brand.mint, in: .capsule)
      }
      .buttonStyle(.plain)
      .padding(.horizontal, 22)
      .padding(.vertical, 12)
    }
    .foregroundStyle(.white)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Brand.nightMiddle.ignoresSafeArea())
    .environment(\.colorScheme, .dark)
    .animation(.smooth, value: page)
    .sensoryFeedback(.selection, trigger: page)
    .onAppear {
      withAnimation(reduceMotion ? .none : .smooth(duration: 0.8).delay(0.2)) { shown = true }
    }
    .task { await model.loadQuotes() }
    .onChange(of: page) {
      shown = false
      withAnimation(reduceMotion ? .none : .smooth(duration: 0.8).delay(0.15)) { shown = true }
    }
  }
}

private enum EcosystemPage: Int, CaseIterable, Identifiable {
  case iPhone, watch, mac, siri

  var id: Int { rawValue }

  var title: LocalizedStringKey {
    switch self {
    case .iPhone: "iPhone and iPad"
    case .watch: "Apple Watch"
    case .mac: "Mac"
    case .siri: "Siri and Ask Dippy"
    }
  }

  var detail: LocalizedStringKey {
    switch self {
    case .iPhone: "Your odds and the Dip Radar on your Home Screen, and your whole portfolio live on the Lock Screen."
    case .watch: "Your closest plan on your wrist, and a tap the moment a stock enters your zone."
    case .mac: "Your portfolio in the menu bar all day, with every chart and report a click away."
    case .siri: "Ask “How's my portfolio in Dipwise?” anywhere, or chat with Dippy about your plans."
    }
  }

  var symbol: String {
    switch self {
    case .iPhone: "iphone"
    case .watch: "applewatch"
    case .mac: "macbook"
    case .siri: "waveform"
    }
  }
}

private struct EcosystemCard: View {
  var page: EcosystemPage
  var isShown: Bool
  var model: OnboardingModel

  var body: some View {
    VStack(spacing: 22) {
      hero
        .frame(maxHeight: .infinity, alignment: .bottom)
        .scaleEffect(isShown ? 1 : 0.94)
        .opacity(isShown ? 1 : 0.5)
        .accessibilityHidden(true)
      VStack(spacing: 8) {
        Text(page.title).font(.title2.bold())
        Text(page.detail)
          .font(.body)
          .foregroundStyle(.white.opacity(0.82))
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
      }
      .frame(maxWidth: 440)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  /// The same devices and the same screens as the intro and the App Store, so Pro looks like the app people chose.
  @ViewBuilder
  private var hero: some View {
    switch page {
    case .iPhone:
      PhoneMockup(visibleHeight: 470, scale: 1) {
        WidgetShowcaseStep(model: model, showsScreenOnly: true)
      }
      .modifier(FitsStage(natural: PhoneMockup<EmptyView>.naturalSize(visibleHeight: 470)))
    case .watch:
      WatchShowcaseStep(model: model, showsDeviceOnly: true)
    case .mac:
      MacPanelShowcase(model: model)
        .modifier(FitsStage(natural: MacPanelShowcase.natural))
    case .siri:
      VStack(alignment: .leading, spacing: 14) {
        LivelyOwl(mood: .calm)
          .frame(width: StepOwl.size.width * 0.7, height: StepOwl.size.height * 0.7)
          .frame(maxWidth: .infinity)
        bubble("How's my portfolio in Dipwise?", isDippy: false)
        bubble("$122,064, up 0.5% today. NVDA is 4.7% from your buy zone.", isDippy: true)
      }
      .frame(maxWidth: 320)
    }
  }

  private func bubble(_ text: LocalizedStringKey, isDippy: Bool) -> some View {
    HStack {
      if !isDippy { Spacer(minLength: 0) }
      Text(text)
        .font(.body.weight(.semibold))
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(isDippy ? AnyShapeStyle(Brand.nightTop) : AnyShapeStyle(Brand.mint),
                    in: .rect(cornerRadius: 20, style: .continuous))
        .foregroundStyle(isDippy ? AnyShapeStyle(.white) : AnyShapeStyle(Brand.owlInk))
      if isDippy { Spacer(minLength: 0) }
    }
  }
}

/// The Mac menu bar with Dipwise's panel open, drawn like the real one: the same navy, rows and tabs.
struct MacPanelShowcase: View {
  var model: OnboardingModel
  static let natural = CGSize(width: 360, height: 300)

  private var rows: [Quote] {
    model.previewSymbols.compactMap { model.quotes[$0] }.sorted { abs($0.change) > abs($1.change) }.prefix(4).map { $0 }
  }

  var body: some View {
    VStack(spacing: 8) {
      HStack(spacing: 10) {
        Image(systemName: "apple.logo")
        Text("Finder").fontWeight(.semibold)
        Spacer()
        HStack(spacing: 5) {
          OwlMark().frame(width: 14, height: 16)
          Text("+0.5%").font(.caption.weight(.bold).monospacedDigit())
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(.white.opacity(0.18), in: .rect(cornerRadius: 5))
        Text("9:41").monospacedDigit()
      }
      .font(.caption)
      .padding(.horizontal, 12)
      .frame(height: 28)
      .background(.white.opacity(0.1), in: .rect(cornerRadius: 9))

      VStack(alignment: .leading, spacing: 12) {
        HStack(alignment: .top) {
          VStack(alignment: .leading, spacing: 2) {
            Text("Portfolio").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.7))
            Text("$122,064").font(.title2.bold().monospacedDigit())
            Text("+0.5% today").font(.caption.weight(.semibold)).foregroundStyle(Palette.buy)
          }
          Spacer()
          OwlMark().frame(width: 38, height: 44)
        }
        HStack(spacing: 0) {
          ForEach(["Movers", "Plans", "Dividends"], id: \.self) { tab in
            Text(LocalizedStringKey(tab))
              .font(.caption.weight(.semibold))
              .frame(maxWidth: .infinity, minHeight: 26)
              .background(tab == "Movers" ? .white.opacity(0.16) : .clear, in: .capsule)
          }
        }
        .padding(3)
        .background(.white.opacity(0.07), in: .capsule)
        ForEach(rows, id: \.symbol) { quote in
          HStack(spacing: 10) {
            TickerBadge(symbol: quote.symbol, size: 26)
            Text(quote.symbol).font(.subheadline.weight(.bold))
            Text(quote.formatted(quote.price)).font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.7))
            Spacer()
            Text(quote.change.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())))
              .font(.subheadline.weight(.bold).monospacedDigit())
              .foregroundStyle(quote.change >= 0 ? Palette.buy : Palette.sell)
          }
        }
      }
      .padding(16)
      .frame(width: 300)
      .background(Brand.nightMiddle, in: .rect(cornerRadius: 16, style: .continuous))
      .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.14)) }
      .shadow(color: DeviceFinish.shadow, radius: 24, y: 14)
      .frame(maxWidth: .infinity, alignment: .trailing)
    }
    .foregroundStyle(.white)
    .frame(width: Self.natural.width, height: Self.natural.height, alignment: .top)
  }
}
