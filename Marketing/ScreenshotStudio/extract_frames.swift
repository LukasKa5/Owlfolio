// Pulls a clip's frames out at 30 fps as PNGs.  Usage: extract_frames <clip> <folder> <width> <height>
import AVFoundation
import AppKit

let args = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: args[1]))
let folder = URL(fileURLWithPath: args[2])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
let done = DispatchSemaphore(value: 0)
Task {
  let seconds = try await asset.load(.duration).seconds
  let generator = AVAssetImageGenerator(asset: asset)
  generator.requestedTimeToleranceBefore = .zero
  generator.requestedTimeToleranceAfter = .zero
  generator.maximumSize = CGSize(width: Double(args[3])!, height: Double(args[4])!)
  generator.appliesPreferredTrackTransform = true
  for index in 0..<Int(seconds * 30) {
    let time = CMTime(value: CMTimeValue(index), timescale: 30)
    guard let (image, _) = try? await generator.image(at: time) else { continue }
    let rep = NSBitmapImageRep(cgImage: image)
    try rep.representation(using: .png, properties: [:])!.write(to: folder.appending(path: String(format: "%04d.png", index)))
  }
  print(args[1], seconds)
  done.signal()
}
done.wait()
