// Encodes a folder of numbered PNG frames into an H.264 .mov with AVFoundation, tagged Rec. 709, for App Store
// header videos, or with "preview" for app previews.
// Usage: encode_frames <frames folder> <output.mov> <fps> [preview]

import AVFoundation
import CoreGraphics
import Foundation
import ImageIO

let arguments = CommandLine.arguments
let folder = URL(fileURLWithPath: arguments[1])
let output = URL(fileURLWithPath: arguments[2])
let fps = Int32(arguments[3]) ?? 30
let isPreview = arguments.count > 4 && arguments[4] == "preview"
let isSocial = arguments.count > 4 && arguments[4] == "social"
let soundtrack = arguments.count > 5 ? URL(fileURLWithPath: arguments[5]) : nil
let addsAudio = isPreview || soundtrack != nil

let frames = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
    .filter { $0.pathExtension == "png" }
    .sorted { $0.lastPathComponent < $1.lastPathComponent }

func image(at url: URL) -> CGImage {
    let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
    return CGImageSourceCreateImageAtIndex(source, 0, nil)!
}

let first = image(at: frames[0])
let width = first.width, height = first.height
try? FileManager.default.removeItem(at: output)

let videoOutput = addsAudio ? output.deletingPathExtension().appendingPathExtension("video.mov") : output
try? FileManager.default.removeItem(at: videoOutput)
let writer = try AVAssetWriter(outputURL: videoOutput, fileType: .mov)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264,
    AVVideoWidthKey: width,
    AVVideoHeightKey: height,
    AVVideoColorPropertiesKey: [
        AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
        AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
        AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
    ],
    AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: isPreview ? 11_000_000 : (isSocial ? 14_000_000 : 60_000_000),
        AVVideoProfileLevelKey: isPreview ? AVVideoProfileLevelH264High40 : AVVideoProfileLevelH264HighAutoLevel,
        AVVideoExpectedSourceFrameRateKey: fps,
        AVVideoMaxKeyFrameIntervalKey: fps,
    ],
])
input.expectsMediaDataInRealTime = false
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    kCVPixelBufferWidthKey as String: width,
    kCVPixelBufferHeightKey as String: height,
])
writer.add(input)
writer.startWriting()
writer.startSession(atSourceTime: .zero)

for (index, url) in frames.enumerated() {
    while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.005) }
    var made: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &made)
    let buffer = made!
    CVPixelBufferLockBaseAddress(buffer, [])
    let context = CGContext(
        data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height, bitsPerComponent: 8,
        bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    context.draw(image(at: url), in: CGRect(x: 0, y: 0, width: width, height: height))
    CVPixelBufferUnlockBaseAddress(buffer, [])
    adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(index), timescale: fps))
}

input.markAsFinished()
let done = DispatchSemaphore(value: 0)
writer.finishWriting { done.signal() }
done.wait()
guard writer.status == .completed else {
  print("failed: \(String(describing: writer.error))")
  exit(1)
}

// App previews need a stereo AAC track, even a silent one, and nothing else about the picture changes.
if addsAudio {
  let seconds = Double(frames.count) / Double(fps)
  let audioURL = soundtrack ?? output.deletingPathExtension().appendingPathExtension("silence.m4a")
  if soundtrack == nil { try? FileManager.default.removeItem(at: audioURL) }
  let settings: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48_000, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 256_000]
  if soundtrack == nil {
    let file = try AVAudioFile(forWriting: audioURL, settings: settings)
    let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(48_000))!
    buffer.frameLength = buffer.frameCapacity
    for channel in 0..<Int(file.processingFormat.channelCount) {
      memset(buffer.floatChannelData![channel], 0, Int(buffer.frameLength) * MemoryLayout<Float>.size)
    }
    for _ in 0..<Int(seconds.rounded(.up)) { try file.write(from: buffer) }
  }
  let merged = DispatchSemaphore(value: 0)
  Task {
    let composition = AVMutableComposition()
    let video = AVURLAsset(url: videoOutput), audio = AVURLAsset(url: audioURL)
    let range = CMTimeRange(start: .zero, duration: try await video.load(.duration))
    let v = try await video.loadTracks(withMediaType: .video)[0], a = try await audio.loadTracks(withMediaType: .audio)[0]
    try composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!.insertTimeRange(range, of: v, at: .zero)
    try composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)!.insertTimeRange(range, of: a, at: .zero)
    try? FileManager.default.removeItem(at: output)
    let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough)!
    try await session.export(to: output, as: .mov)
    merged.signal()
  }
  merged.wait()
  try? FileManager.default.removeItem(at: videoOutput)
  if soundtrack == nil { try? FileManager.default.removeItem(at: audioURL) }
}
print("wrote \(output.path)")
