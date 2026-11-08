import AVFoundation
import Observation

/// Dippy reads a summary aloud, like Speechify reads a page: for people who'd rather listen than read numbers, with
/// low vision, dyslexia, or just their hands full. It speaks in the app's language, at the reader's own speech rate,
/// and ducks other audio instead of stopping it.
@MainActor @Observable
final class DippyVoice: NSObject {
  static let shared = DippyVoice()

  private(set) var isSpeaking = false
  private let synthesizer = AVSpeechSynthesizer()

  override private init() {
    super.init()
    synthesizer.delegate = self
    #if os(iOS)
    // The system's own speech session, which ducks music instead of stopping it.
    synthesizer.usesApplicationAudioSession = false
    #endif
  }

  /// Speaks the text, or stops if Dippy is already talking.
  func toggle(_ text: String) {
    if isSpeaking {
      synthesizer.stopSpeaking(at: .word)
      return
    }
    let utterance = AVSpeechUtterance(string: text)
    let language = Locale.current.language
    let code = [language.languageCode?.identifier, language.region?.identifier].compactMap(\.self).joined(separator: "-")
    utterance.voice = AVSpeechSynthesisVoice(language: code) ?? AVSpeechSynthesisVoice(language: language.languageCode?.identifier)
    utterance.prefersAssistiveTechnologySettings = true
    isSpeaking = true
    synthesizer.speak(utterance)
  }

  func stop() {
    synthesizer.stopSpeaking(at: .immediate)
  }
}

extension DippyVoice: AVSpeechSynthesizerDelegate {
  nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    Task { @MainActor in self.isSpeaking = false }
  }

  nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
    Task { @MainActor in self.isSpeaking = false }
  }
}
