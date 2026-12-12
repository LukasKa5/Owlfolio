#if DEBUG
import SwiftUI

/// Development only: writes the website's living pieces to Documents/web as transparent PNGs, straight from the app's
/// own drawings: Dippy at every step of his wave and his blink, and the intro's Apple Watch. The website's build
/// script turns the frames into animations. Launch with `-marketingScene web-renders`.
struct WebRenders: View {
  var model: OnboardingModel
  @State private var count = 0

  var body: some View {
    Text("Rendered \(count) images")
      .task { render() }
  }

  private func render() {
    guard let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.appending(path: "web") else { return }
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    // The wing on the right from folded to fully raised, looking a little up as he waves, as LivelyOwl's wave does.
    for step in 0...22 {
      let wing = Double(step) * 0.05
      let lift = min(1, wing / 1.05)
      save(owl(rightWing: wing, look: CGSize(width: 0.2 * lift, height: -0.2 * lift)), name: String(format: "wave-%02d", step), in: folder)
    }
    for step in 0...4 {
      save(owl(blink: Double(step) / 4), name: "blink-\(step)", in: folder)
    }
    let watch = WatchShowcaseStep(model: model, showsDeviceOnly: true)
      .frame(width: 280, height: 440)
      .padding(40)
    save(watch, name: "watch", in: folder, scale: 4)
  }

  private func owl(rightWing: Double = 0, blink: Double = 0, look: CGSize = .zero) -> some View {
    OwlMark(blink: blink, lookOffset: look, rightWing: rightWing)
      .frame(width: 170, height: 196)
      .padding(.horizontal, 90)
      .padding(.top, 70)
      .padding(.bottom, 20)
  }

  private func save(_ view: some View, name: String, in folder: URL, scale: CGFloat = 3) {
    let renderer = ImageRenderer(content: view)
    renderer.scale = scale
    #if os(iOS)
    if let data = renderer.uiImage?.pngData() {
      try? data.write(to: folder.appending(path: "\(name).png"))
      count += 1
    }
    #endif
  }
}
#endif
