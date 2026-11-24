import FoundationModels
import SwiftData
import SwiftUI

/// "Ask Dippy": questions about Dipwise and your own plans, answered by Apple's on-device model, so nothing leaves the
/// device. Where Apple Intelligence isn't available, Dippy answers the common questions from his own notes.
struct AskDippyView: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(Router.self) private var router
  @Query private var holdings: [Holding]
  @Environment(QuoteStore.self) private var quotes
  @State private var messages: [DippyMessage] = [DippyMessage(isDippy: true, text: String(localized: "Hi, I'm Dippy! Ask me anything about Owlfolio or your plans."))]
  @State private var draft = ""
  @State private var isThinking = false
  @State private var session: LanguageModelSession?
  @FocusState private var isTyping: Bool
  @Environment(\.openURL) private var openURL

  private var isModelAvailable: Bool {
    if case .available = SystemLanguageModel.default.availability { return true }
    return false
  }

  var body: some View {
    NavigationStack {
      Group {
      ScrollViewReader { reader in
        ScrollView {
          VStack(alignment: .leading, spacing: 14) {
            ForEach(messages) { message in
              bubble(message)
                .id(message.id)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if isThinking {
              HStack(spacing: 8) {
                LivelyOwl(hopsOnTap: false, mood: .calm).frame(width: 30, height: 34)
                ProgressView()
              }
              .id("thinking")
            }
            if messages.count == 1 {
              suggestions
            }
          }
          .padding(20)
          .frame(maxWidth: 700)
          .frame(maxWidth: .infinity)
          .dipwiseNoSideScroll()
        }
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: messages.count) {
          withAnimation(.smooth) { reader.scrollTo(messages.last?.id, anchor: .bottom) }
        }
      }
      .background(Palette.canvas)
      .safeAreaInset(edge: .bottom) { composer }
      .navigationTitle("Ask Dippy")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .close) { dismiss() }
        }
      }
      }
      .dipwiseSheetBars()
    }
    .dipwiseMacSheet(width: 560, height: 680)
  }

  private func bubble(_ message: DippyMessage) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      text(message)
      if let action = message.action {
        // Dippy takes the user there: the chat closes and the screen opens.
        Button {
          dismiss()
          Task {
            try? await Task.sleep(for: .milliseconds(350))
            router.perform(action)
          }
        } label: {
          Label(action.title, systemImage: action.systemImage)
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 14)
            .frame(minHeight: 40)
            .background(Palette.buy, in: .capsule)
            .foregroundStyle(Palette.onTint)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .padding(.leading, 38)
        .accessibilityHint("Closes the chat and opens it")
      }
      if message.question != nil {
        feedback(message)
          .padding(.leading, 38)
      }
    }
  }

  /// Under every answer: helped, or didn't. "Didn't help" opens an email to a person with the question and the answer
  /// already in it, so nobody is ever stuck with an owl that doesn't understand.
  @ViewBuilder
  private func feedback(_ message: DippyMessage) -> some View {
    if message.isRated {
      Label("Thanks for telling me", systemImage: "checkmark")
        .font(.caption.weight(.semibold))
        .foregroundStyle(Palette.secondaryText)
        .transition(.opacity)
    } else {
      // A matching pair, the way chat apps ask: same size, same weight, neither louder than the other.
      HStack(spacing: 6) {
        rating("Helpful", systemImage: "hand.thumbsup") { rate(message, helped: true) }
        rating("This Didn't Help", systemImage: "hand.thumbsdown") { rate(message, helped: false) }
      }
      .font(.footnote.weight(.semibold))
      .foregroundStyle(Palette.secondaryText)
      .buttonStyle(.plain)
    }
  }

  private func rating(_ title: LocalizedStringKey, systemImage: String, action: @escaping () -> Void) -> some View {
    Button(title, systemImage: systemImage, action: action)
      .labelStyle(.iconOnly)
      .font(.subheadline.weight(.semibold))
      .frame(width: 36, height: 36)
      .background(Palette.card, in: .circle)
      .contentShape(.circle)
      .dipwiseHoverLift()
  }

  private func rate(_ message: DippyMessage, helped: Bool) {
    guard let index = messages.firstIndex(where: { $0.id == message.id }) else { return }
    withAnimation(.smooth) { messages[index].isRated = true }
    guard !helped else { return }
    withAnimation(.smooth) {
      messages.append(DippyMessage(isDippy: true, text: String(localized: "Sorry about that! I've opened an email to the people who made me, with your question in it. A real person will write back.")))
    }
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    let body = String(localized: "My question:\n\(message.question ?? "")\n\nDippy's answer:\n\(message.text)\n\nWhat I was looking for:\n")
    var components = URLComponents()
    components.scheme = "mailto"
    components.path = AppLinks.supportEmail
    components.queryItems = [URLQueryItem(name: "subject", value: "Owlfolio \(version): Ask Dippy"), URLQueryItem(name: "body", value: body)]
    if let url = components.url { openURL(url) }
  }

  private func text(_ message: DippyMessage) -> some View {
    HStack(alignment: .bottom, spacing: 8) {
      if message.isDippy {
        OwlMark().frame(width: 30, height: 34).accessibilityHidden(true)
      } else {
        Spacer(minLength: 40)
      }
      Text(message.text)
        .font(.body)
        .textSelection(.enabled)
        .foregroundStyle(message.isDippy ? AnyShapeStyle(.primary) : AnyShapeStyle(Palette.onTint))
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(message.isDippy ? AnyShapeStyle(Palette.card) : AnyShapeStyle(Palette.buy),
                    in: .rect(cornerRadius: 20, style: .continuous))
        .fixedSize(horizontal: false, vertical: true)
      if message.isDippy { Spacer(minLength: 40) }
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel(message.isDippy ? "Dippy: \(message.text)" : message.text)
  }

  private var suggestions: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Try asking").font(.caption.weight(.bold)).foregroundStyle(Palette.secondaryText)
      FlowLayout(spacing: 8) {
        ForEach(DippyFAQ.questions, id: \.self) { question in
          Button(question) { send(question) }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Palette.buy.opacity(0.12), in: .capsule)
            .foregroundStyle(Palette.buy)
            .buttonStyle(.plain)
        }
      }
    }
    .padding(.top, 6)
  }

  private var composer: some View {
    HStack(spacing: 10) {
      TextField("Ask Dippy…", text: $draft, axis: .vertical)
        .lineLimit(1...4)
        .focused($isTyping)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Palette.card, in: .rect(cornerRadius: 20, style: .continuous))
        .onSubmit { send(draft) }
      Button {
        send(draft)
      } label: {
        Image(systemName: "arrow.up")
          .font(.headline)
          .foregroundStyle(Palette.onTint)
          .frame(width: 40, height: 40)
          .background(Palette.buy, in: .circle)
      }
      .buttonStyle(.plain)
      .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty || isThinking)
      .accessibilityLabel("Send")
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 10)
    .background(.bar)
  }

  private func send(_ text: String) {
    let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !question.isEmpty, !isThinking else { return }
    draft = ""
    withAnimation(.smooth) { messages.append(DippyMessage(isDippy: false, text: question)) }
    isThinking = true
    Task {
      let reply = await answer(question)
      withAnimation(.smooth) {
        isThinking = false
        messages.append(DippyMessage(isDippy: true, text: reply.text, action: reply.action, question: question))
      }
    }
  }

  private func answer(_ question: String) async -> (text: String, action: DippyAction?) {
    let fallback = DippyFAQ.reply(for: question)
    guard isModelAvailable else { return fallback }
    do {
      let language = Locale.current.localizedString(forLanguageCode: Locale.current.language.languageCode?.identifier ?? "en") ?? "English"
      let session = self.session ?? LanguageModelSession(instructions: DippyFAQ.instructions(context: userContext, language: language))
      self.session = session
      let reply = try await session.respond(to: question, generating: DippyReply.self).content
      return (reply.answer, DippyAction(rawValue: reply.destination) ?? fallback.action)
    } catch {
      return fallback
    }
  }

  /// What Dippy knows about this user, so answers can be about their own plans. It stays on the device.
  private var userContext: String {
    let lines = holdings.prefix(12).map { holding -> String in
      let price = quotes[holding.symbol].map { $0.formatted($0.price) } ?? "unknown"
      let plans = holding.activeAlerts.map { alert in
        quotes[alert.symbol].map { alert.summary(for: $0) } ?? alert.kind.title
      }
      return "\(holding.symbol): price \(price), \(holding.isOwned ? "owns \(holding.shares.formatted()) shares" : "watching"); plans: \(plans.isEmpty ? "none" : plans.joined(separator: "; "))"
    }
    return lines.isEmpty ? "The user has no stocks yet." : lines.joined(separator: "\n")
  }
}

struct DippyMessage: Identifiable {
  var id = UUID()
  var isDippy: Bool
  var text: String
  var action: DippyAction?
  /// What the user asked, for an answer, so "This didn't help" can pass both on to a person.
  var question: String?
  var isRated = false
}

/// Dippy's answer and, when it helps, the place in Dipwise he takes the user to.
@Generable
struct DippyReply {
  @Guide(description: "Dippy's answer, two to four short, warm sentences that say exactly where to tap.")
  var answer: String
  @Guide(description: "The one place in the app that helps most, or none.", .anyOf(DippyAction.allCases.map(\.rawValue) + ["none"]))
  var destination: String
}
