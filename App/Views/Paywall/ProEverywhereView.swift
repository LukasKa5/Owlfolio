import SwiftUI

/// Right after "You're Pro": the same Pro on every Apple device, one device at a time. Each page draws the device
/// from SF Symbols and lays the real Dipwise glance on it (a widget, a complication, the menu bar), then ends with
/// an optional sign-in.
struct ProEverywhereView: View {
  var onDone: () -> Void
  @State private var page = 0
  @State private var shown = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private let pages = EcosystemPage.allCases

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

      TabView(selection: $page) {
        ForEach(pages) { item in
          EcosystemCard(page: item, isShown: shown && page == item.rawValue)
            .tag(item.rawValue)
            .padding(.horizontal, 24)
        }
      }
      #if os(iOS)
      .tabViewStyle(.page(indexDisplayMode: .never))
      #endif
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

  var body: some View {
    VStack(spacing: 22) {
      ZStack {
        Image(systemName: page.symbol)
          .font(.system(size: page == .mac ? 220 : 210, weight: .ultraLight))
          .foregroundStyle(.white.opacity(0.85))
        glance
          .scaleEffect(isShown ? 1.45 : 1.1)
          .opacity(isShown ? 1 : 0)
          .offset(y: isShown ? 0 : 16)
      }
      .frame(height: 300)
      .accessibilityHidden(true)
      VStack(spacing: 8) {
        Text(page.title).font(.title2.bold())
        Text(page.detail)
          .font(.body)
          .foregroundStyle(.white.opacity(0.82))
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
      }
      .opacity(isShown ? 1 : 0.4)
    }
    .frame(maxWidth: 440)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  /// The piece of Dipwise that lives on that device, drawn in the app's own colors.
  @ViewBuilder
  private var glance: some View {
    switch page {
    case .iPhone:
      HStack(spacing: 8) {
        tile {
          VStack(spacing: 2) {
            ZStack {
              Circle().stroke(.white.opacity(0.16), lineWidth: 5)
              Circle().trim(from: 0, to: isShown ? 0.66 : 0).stroke(Brand.mint, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
              Text("66%").font(.caption2.bold())
            }
            .frame(width: 38, height: 38)
            Text("NVDA").font(.system(size: 8, weight: .semibold))
          }
        }
        tile {
          VStack(alignment: .leading, spacing: 2) {
            Text("Portfolio").font(.system(size: 7, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
            Text("+0.5%").font(.caption.bold()).foregroundStyle(Brand.mint)
            Capsule().fill(Brand.mint).frame(width: isShown ? 40 : 0, height: 3)
          }
        }
      }
      .offset(y: -6)
    case .watch:
      tile {
        VStack(spacing: 1) {
          Text("AMZN").font(.system(size: 9, weight: .bold))
          Text("3.6%").font(.headline.bold()).foregroundStyle(Brand.mint)
          Text("to buy zone").font(.system(size: 7)).foregroundStyle(.white.opacity(0.7))
        }
      }
      .frame(width: 66)
    case .mac:
      VStack(spacing: 0) {
        HStack(spacing: 4) {
          Image(systemName: "arrow.up.right").font(.system(size: 8, weight: .bold))
          Text("+0.5%").font(.system(size: 9, weight: .bold))
        }
        .foregroundStyle(Brand.mint)
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(.white.opacity(0.12), in: .capsule)
        tile {
          VStack(alignment: .leading, spacing: 3) {
            Text("$122,064").font(.caption.bold())
            ForEach(["META +2.6%", "NVDA +1.0%"], id: \.self) { row in
              Text(row).font(.system(size: 8, weight: .semibold)).foregroundStyle(Brand.mint)
            }
          }
        }
        .padding(.top, 4)
      }
      .offset(y: -22)
    case .siri:
      VStack(alignment: .leading, spacing: 6) {
        bubble("How's my portfolio in Dipwise?", isDippy: false)
        bubble("$122,064, up 0.5% today.", isDippy: true)
      }
      .frame(width: 230)
    }
  }

  private func tile<Content: View>(@ViewBuilder content: () -> Content) -> some View {
    content()
      .padding(8)
      .background(Brand.nightMiddle, in: .rect(cornerRadius: 12, style: .continuous))
      .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(0.18)) }
  }

  private func bubble(_ text: LocalizedStringKey, isDippy: Bool) -> some View {
    HStack {
      if !isDippy { Spacer(minLength: 0) }
      if isDippy { OwlMark().frame(width: 22, height: 26) }
      Text(text)
        .font(.footnote.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(isDippy ? AnyShapeStyle(.white.opacity(0.12)) : AnyShapeStyle(Brand.mint.opacity(0.9)),
                    in: .rect(cornerRadius: 16, style: .continuous))
        .foregroundStyle(isDippy ? AnyShapeStyle(.white) : AnyShapeStyle(Brand.owlInk))
      if isDippy { Spacer(minLength: 0) }
    }
  }
}
