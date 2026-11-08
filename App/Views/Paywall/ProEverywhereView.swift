import SwiftUI

/// Right after "You're Pro": Pro on every Apple device, one device at a time, with the same real devices and live
/// screens as the intro and the App Store. It ends in a little chat with Dippy, whose answer holds the sign-in.
/// One pager for iPhone, iPad and Mac: swipe, click a dot, or press Next.
struct ProEverywhereView: View {
  var onDone: () -> Void
  @State private var page = Self.startPage
  @State private var shown = false
  @State private var direction = 1.0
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

  private func go(to target: Int) {
    guard pages.indices.contains(target), target != page else { return }
    direction = target > page ? 1 : -1
    withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.45)) { page = target }
  }

  var body: some View {
    VStack(spacing: 0) {
      (Text("Pro, ") + Text("everywhere").foregroundStyle(Brand.mint) + Text(" you are"))
        .font(.largeTitle.bold())
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.7)
        .padding(.top, 40)
        .padding(.horizontal, 24)

      GeometryReader { geometry in
        ZStack {
          EcosystemCard(page: pages[page], isShown: shown, model: model)
            .id(page)
            .transition(.asymmetric(insertion: .move(edge: direction > 0 ? .trailing : .leading).combined(with: .opacity),
                                    removal: .move(edge: direction > 0 ? .leading : .trailing).combined(with: .opacity)))
        }
        .padding(.horizontal, 24)
        .frame(width: geometry.size.width, height: geometry.size.height)
        .clipped()
        .contentShape(.rect)
        .gesture(DragGesture(minimumDistance: 30).onEnded { value in
          guard abs(value.translation.width) > abs(value.translation.height) else { return }
          go(to: page + (value.translation.width < 0 ? 1 : -1))
        })
        // The same stage as the intro: every device fills the same space.
        .environment(\.onboardingStage, CGSize(width: min(geometry.size.width - 48, 560), height: max(geometry.size.height - 170, 220)))
      }
      .frame(maxHeight: .infinity)

      HStack(spacing: 6) {
        ForEach(pages) { item in
          Button { go(to: item.rawValue) } label: {
            Capsule()
              .fill(item.rawValue == page ? AnyShapeStyle(Brand.mint) : AnyShapeStyle(.white.opacity(0.3)))
              .frame(width: item.rawValue == page ? 22 : 8, height: 8)
              .frame(width: 30, height: 44)
              .contentShape(.rect)
          }
          .buttonStyle(.plain)
          .accessibilityLabel(item.title)
          .accessibilityAddTraits(item.rawValue == page ? [.isSelected] : [])
        }
      }

      Button {
        if page < pages.count - 1 { go(to: page + 1) } else { onDone() }
      } label: {
        Text(page < pages.count - 1 ? "Next" : "Start Using Pro")
          .font(.headline)
          .foregroundStyle(Palette.onTint)
          .frame(maxWidth: 420, minHeight: 54)
          .background(Brand.mint, in: .capsule)
          .contentShape(.capsule)
      }
      .buttonStyle(.plain)
      .keyboardShortcut(.defaultAction)
      .padding(.horizontal, 22)
      .padding(.top, 4)
      .padding(.bottom, 16)
    }
    .foregroundStyle(.white)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Brand.nightMiddle.ignoresSafeArea())
    .environment(\.colorScheme, .dark)
    .sensoryFeedback(.selection, trigger: page)
    .onAppear {
      withAnimation(reduceMotion ? .none : .smooth(duration: 0.8).delay(0.2)) { shown = true }
    }
    .task { await model.loadQuotes() }
  }
}

private enum EcosystemPage: Int, CaseIterable, Identifiable {
  case iPhone, watch, mac, together

  var id: Int { rawValue }

  var title: LocalizedStringKey {
    switch self {
    case .iPhone: "iPhone and iPad"
    case .watch: "Apple Watch"
    case .mac: "Mac"
    case .together: "On all your devices"
    }
  }

  var detail: LocalizedStringKey? {
    switch self {
    case .iPhone: "Your odds and the Dip Radar on your Home Screen, and your whole portfolio live on the Lock Screen."
    case .watch: "Your closest plan on your wrist, and a tap the moment a stock enters your zone."
    case .mac: "Your portfolio in the menu bar all day, with every chart and report a click away."
    case .together: nil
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
        .frame(maxHeight: .infinity, alignment: page == .together ? .center : .bottom)
        .scaleEffect(isShown ? 1 : 0.94)
        .opacity(isShown ? 1 : 0.5)
      if let detail = page.detail {
        VStack(spacing: 8) {
          Text(page.title).font(.title2.bold())
          Text(detail)
            .font(.body)
            .foregroundStyle(.white.opacity(0.82))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 460)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  @ViewBuilder
  private var hero: some View {
    switch page {
    case .iPhone:
      PhoneMockup(visibleHeight: 470, scale: 1) {
        WidgetShowcaseStep(model: model, showsScreenOnly: true)
      }
      .modifier(FitsStage(natural: PhoneMockup<EmptyView>.naturalSize(visibleHeight: 470)))
      .accessibilityHidden(true)
    case .watch:
      WatchShowcaseStep(model: model, showsDeviceOnly: true)
        .accessibilityHidden(true)
    case .mac:
      MacBookShowcase(model: model)
        .modifier(FitsStage(natural: MacBookShowcase.natural))
        .accessibilityHidden(true)
    case .together:
      DippyChat()
    }
  }
}

/// The last page: the three devices, one sentence, and the sign-in. Calm and centered, so it reads at a glance even on
/// iPhone Duo's short outer display, where it scrolls instead of squeezing.
private struct DippyChat: View {
  @State private var account = AccountStore.shared
  @State private var showsEmail = false

  var body: some View {
    GeometryReader { geometry in
      ScrollView {
        VStack(spacing: 20) {
          HStack(spacing: 14) {
            ForEach(["iphone", "applewatch", "laptopcomputer"], id: \.self) { symbol in
              Image(systemName: symbol)
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(Brand.mint)
                .frame(width: 60, height: 60)
                .background(Brand.nightTop, in: .circle)
            }
          }
          .accessibilityHidden(true)

          VStack(spacing: 8) {
            Text(account.account == nil ? "Your stocks on every device" : "You're all set")
              .font(.title2.bold())
              .multilineTextAlignment(.center)
            Text(account.account == nil
                 ? "Sign in once, and your stocks, plans and alerts follow you. Pro already does."
                 : "Your stocks, plans and alerts are already on every device with your Apple Account.")
              .font(.body)
              .foregroundStyle(.white.opacity(0.82))
              .multilineTextAlignment(.center)
              .fixedSize(horizontal: false, vertical: true)
          }

          if account.account == nil {
            VStack(spacing: 4) {
              SignInButtons(isOnDark: true)
              Button("Use Email Instead") { showsEmail = true }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Brand.mint)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(.rect)
                .buttonStyle(.plain)
            }
            Text("Optional. Without signing in, everything stays on this device.")
              .font(.footnote)
              .foregroundStyle(.white.opacity(0.65))
              .multilineTextAlignment(.center)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        .frame(maxWidth: 400)
        .frame(maxWidth: .infinity, minHeight: geometry.size.height)
      }
      .scrollIndicators(.hidden)
      .scrollBounceBehavior(.basedOnSize)
    }
    .dipwiseSheet(isPresented: $showsEmail) { CreateAccountView(onDone: {}) }
  }
}

/// A MacBook on a desk: its desktop, the macOS menu bar with Dipwise's item (an arrow and today's change, like the real
/// one), and Dipwise's panel dropping down from it.
struct MacBookShowcase: View {
  var model: OnboardingModel
  static let natural = CGSize(width: 560, height: 380)

  private var rows: [Quote] {
    model.previewSymbols.compactMap { model.quotes[$0] }.sorted { abs($0.change) > abs($1.change) }.prefix(3).map { $0 }
  }

  var body: some View {
    VStack(spacing: 0) {
      // The lid: black bezel, the desktop inside.
      ZStack(alignment: .top) {
        DipwiseWallpaper()
        VStack(spacing: 0) {
          menuBar
          HStack {
            Spacer()
            panel.padding(.trailing, 70)
          }
          .padding(.top, 4)
          Spacer(minLength: 0)
        }
      }
      .frame(width: 520, height: 330)
      .clipShape(.rect(cornerRadius: 8, style: .continuous))
      .padding(10)
      .background(Color(white: 0.06), in: UnevenRoundedRectangle(topLeadingRadius: 18, topTrailingRadius: 18))
      .overlay(alignment: .top) {
        // The notch.
        UnevenRoundedRectangle(bottomLeadingRadius: 6, bottomTrailingRadius: 6).fill(Color(white: 0.06)).frame(width: 64, height: 12).padding(.top, 10)
      }
      // The base.
      UnevenRoundedRectangle(bottomLeadingRadius: 14, bottomTrailingRadius: 14)
        .fill(LinearGradient(colors: [Color(white: 0.78), Color(white: 0.55)], startPoint: .top, endPoint: .bottom))
        .frame(width: 560, height: 16)
        .overlay(alignment: .top) {
          UnevenRoundedRectangle(bottomLeadingRadius: 6, bottomTrailingRadius: 6).fill(Color(white: 0.45)).frame(width: 90, height: 6)
        }
    }
    .shadow(color: DeviceFinish.shadow, radius: 24, y: 14)
    .frame(width: Self.natural.width, height: Self.natural.height)
  }

  private var menuBar: some View {
    HStack(spacing: 12) {
      Image(systemName: "apple.logo")
      Text("Dipwise").fontWeight(.bold)
      Text("File")
      Text("View")
      Spacer()
      HStack(spacing: 3) {
        Image(systemName: "arrow.up.right")
        Text("+0.5%").monospacedDigit()
      }
      .fontWeight(.semibold)
      .padding(.horizontal, 6)
      .padding(.vertical, 1)
      .background(.white.opacity(0.25), in: .rect(cornerRadius: 4))
      Image(systemName: "wifi")
      Image(systemName: "switch.2")
      Text("Mon 9:41")
    }
    .font(.system(size: 11))
    .foregroundStyle(.white)
    .padding(.horizontal, 12)
    .frame(height: 22)
    .background(.black.opacity(0.28))
  }

  private var panel: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .top) {
        VStack(alignment: .leading, spacing: 1) {
          Text("Portfolio").font(.system(size: 9, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
          Text("$122,064").font(.system(size: 17, weight: .bold).monospacedDigit())
          Text("+0.5% today").font(.system(size: 9, weight: .semibold)).foregroundStyle(Palette.buy)
        }
        Spacer()
        OwlMark().frame(width: 26, height: 30)
      }
      HStack(spacing: 0) {
        ForEach(["Movers", "Plans", "Dividends"], id: \.self) { tab in
          Text(LocalizedStringKey(tab))
            .font(.system(size: 9, weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: 18)
            .background(tab == "Movers" ? .white.opacity(0.16) : .clear, in: .capsule)
        }
      }
      .padding(2)
      .background(.white.opacity(0.07), in: .capsule)
      ForEach(rows, id: \.symbol) { quote in
        HStack(spacing: 6) {
          TickerBadge(symbol: quote.symbol, size: 18)
          Text(quote.symbol).font(.system(size: 10, weight: .bold))
          Spacer()
          Text(quote.change.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())))
            .font(.system(size: 10, weight: .bold).monospacedDigit())
            .foregroundStyle(quote.change >= 0 ? Palette.buy : Palette.sell)
        }
      }
    }
    .padding(10)
    .frame(width: 190)
    .background(Brand.nightMiddle, in: .rect(cornerRadius: 10, style: .continuous))
    .overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.white.opacity(0.18)) }
    .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
    .foregroundStyle(.white)
  }
}
