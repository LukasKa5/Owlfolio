import SwiftUI

/// The intro's last page: Owlfolio on a Mac, an iPad, an iPhone and an Apple Watch. Every screen is the very screenshot
/// the App Store images use, so the intro, the store and the app are one picture: the Mac's window over the sunset
/// forest under a light menu bar, Home on the iPad and the iPhone, and the watch's Good morning with its Portfolio
/// card. The devices come in one after another.
struct DeviceFamily: View {
  /// Everything is drawn at this size and scaled to fit the space it's given.
  private static let natural = CGSize(width: 660, height: 380)

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var shown = 0

  var body: some View {
    GeometryReader { geometry in
      let scale = min(geometry.size.width / Self.natural.width, geometry.size.height / Self.natural.height, 1.3)
      canvas
        .frame(width: Self.natural.width, height: Self.natural.height)
        .scaleEffect(scale)
        .frame(width: geometry.size.width, height: geometry.size.height)
    }
    .accessibilityElement()
    .accessibilityLabel("The same portfolio on a Mac, an iPad, an iPhone and an Apple Watch")
    .task {
      guard !reduceMotion else {
        shown = 4
        return
      }
      for index in 1...4 {
        try? await Task.sleep(for: .milliseconds(index == 1 ? 350 : 260))
        withAnimation(.smooth(duration: 0.9)) { shown = index }
      }
    }
  }

  private var canvas: some View {
    ZStack(alignment: .topLeading) {
      device(0) { mac }
        .position(x: 330, y: 168)
      device(1) { pad }
        .position(x: 112, y: 250)
      device(2) { phone }
        .position(x: 498, y: 252)
      device(3) { watch }
        .position(x: 612, y: 312)
    }
  }

  /// Each device rises gently into place when its turn comes.
  private func device(_ index: Int, @ViewBuilder content: () -> some View) -> some View {
    content()
      .opacity(shown > index ? 1 : 0)
      .offset(y: shown > index ? 0 : 18)
  }

  /// A store screenshot filling a device's screen, starting at its top.
  private func screen(_ name: String, width: CGFloat, height: CGFloat) -> some View {
    Image(name)
      .resizable()
      .aspectRatio(contentMode: .fill)
      .frame(width: width, height: height, alignment: .top)
      .clipped()
  }

  // MARK: Devices

  /// A MacBook over the store images' sunset forest, with Owlfolio's real window on it, as in the store's Mac images.
  private var mac: some View {
    MacMockup {
      ZStack(alignment: .top) {
        Image("ScreenMacDesktop")
          .resizable()
          .aspectRatio(contentMode: .fill)
          .frame(width: MacMockup<EmptyView>.screenSize.width, height: MacMockup<EmptyView>.screenSize.height)
          .clipped()
        VStack(spacing: 0) {
          StoreMenuBar()
          screen("ScreenMac", width: 472, height: 320)
            .clipShape(.rect(cornerRadius: 10, style: .continuous))
            .overlay {
              RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.black.opacity(0.12), lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(0.4), radius: 18, y: 10)
            .padding(.top, 34)
        }
      }
    }
    .scaleEffect(0.66)
    .frame(width: MacMockup<EmptyView>.naturalSize.width * 0.66, height: MacMockup<EmptyView>.naturalSize.height * 0.66)
  }

  /// An iPad in portrait, black glass with thin even borders, showing Home.
  private var pad: some View {
    screen("ScreenIPad", width: 176, height: 235)
      .clipShape(.rect(cornerRadius: 10, style: .continuous))
      .padding(8)
      .background(Color(white: 0.06), in: .rect(cornerRadius: 18, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(DeviceFinish.edge, lineWidth: 1)
      }
      .shadow(color: DeviceFinish.shadow, radius: 18, y: 10)
  }

  /// The real iPhone frame, showing Home.
  private var phone: some View {
    ZStack(alignment: .topLeading) {
      screen("ScreenIPhone", width: PhoneSize.screen.width, height: PhoneSize.screen.height)
        .clipShape(.rect(cornerRadius: PhoneSize.radius, style: .continuous))
        .offset(x: PhoneSize.screenOrigin.x, y: PhoneSize.screenOrigin.y)
      Image("DeviceIPhone")
        .resizable()
        .frame(width: PhoneSize.device.width, height: PhoneSize.device.height)
    }
    .frame(width: PhoneSize.device.width, height: PhoneSize.device.height)
    .scaleEffect(0.25)
    .frame(width: PhoneSize.device.width * 0.25, height: PhoneSize.device.height * 0.25)
    .shadow(color: DeviceFinish.shadow, radius: 14, y: 8)
  }

  /// The real Apple Watch frame, with the watch app's Good morning and Portfolio card.
  private var watch: some View {
    ZStack(alignment: .topLeading) {
      screen("ScreenWatch", width: 208, height: 248)
        .clipShape(.rect(cornerRadius: 42, style: .continuous))
        .offset(x: 36, y: 96)
      Image("DeviceWatch")
        .resizable()
        .frame(width: 280, height: 440)
    }
    .frame(width: 280, height: 440)
    .scaleEffect(0.28)
    .frame(width: 280 * 0.28, height: 440 * 0.28)
    .shadow(color: DeviceFinish.shadow, radius: 10, y: 6)
  }
}

/// A Mac's menu bar as the store's Mac images show it: light, with Owlfolio's menus and its menu bar extra.
private struct StoreMenuBar: View {
  var body: some View {
    HStack(spacing: 14) {
      Image(systemName: "apple.logo")
      Text(verbatim: "Owlfolio").fontWeight(.bold)
      Text("File")
      Text("Edit")
      Text("View")
      Spacer()
      Text(verbatim: "↗ +0.5%")
        .foregroundStyle(Palette.buy)
        .padding(.horizontal, 6)
        .background(.black.opacity(0.06), in: .rect(cornerRadius: 4))
      Image(systemName: "wifi")
      Image(systemName: "battery.100percent")
      Text(verbatim: "9:41")
    }
    .font(.system(size: 11, weight: .medium))
    .foregroundStyle(.black.opacity(0.85))
    .padding(.horizontal, 14)
    .frame(height: MacMenuBar.height)
    .background(.white.opacity(0.82))
    .environment(\.colorScheme, .light)
    .accessibilityHidden(true)
  }
}
