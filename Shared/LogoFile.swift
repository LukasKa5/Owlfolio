import CoreGraphics
import Foundation

/// Company logos live in the App Group, so widgets show the same tiles as the app.
enum LogoFile {
  static var folder: URL {
    let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppGroup.id) ?? URL.cachesDirectory
    let url = base.appending(path: "LogoTiles", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
  }

  static func url(for symbol: String) -> URL { folder.appending(path: "\(symbol.uppercased()).png") }

  /// True when all four corners are solid, meaning the logo brings its own background.
  static func hasOpaqueCorners(_ image: CGImage) -> Bool {
    let side = 8
    var pixels = [UInt8](repeating: 0, count: side * side * 4)
    guard let context = CGContext(data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
    context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
    let corners = [0, side - 1, side * (side - 1), side * side - 1]
    return corners.allSatisfy { pixels[$0 * 4 + 3] > 240 }
  }

  /// True when the logo's visible pixels are nearly all light, like Amazon's white smile.
  static func isMostlyLight(_ image: CGImage) -> Bool {
    let side = 24
    var pixels = [UInt8](repeating: 0, count: side * side * 4)
    guard let context = CGContext(data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
    context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
    var visible = 0.0, light = 0.0
    for index in stride(from: 0, to: pixels.count, by: 4) {
      let alpha = Double(pixels[index + 3]) / 255
      guard alpha > 0.5 else { continue }
      let luminance = (0.299 * Double(pixels[index]) + 0.587 * Double(pixels[index + 1]) + 0.114 * Double(pixels[index + 2])) / 255 / alpha
      visible += 1
      if luminance > 0.88 { light += 1 }
    }
    return visible > 0 && light / visible > 0.7
  }
}
