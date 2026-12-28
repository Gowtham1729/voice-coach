import SwiftUI

/// Finishes a line that was started in an earlier version. New practices start from Library.
struct WriteLineScreen: View {
  @Environment(AppState.self) private var app
  /// Kept until the first take of this line is saved, also when the app closes.
  @AppStorage(LineDraft.key) private var line = ""
  @FocusState private var isFocused: Bool

  var body: some View {
    let draft = LineDraft(line)
    CardPage {
      VStack(alignment: .leading, spacing: 10) {
        Eyebrow("Your line")
        TextField("I’d like a table for two, please.", text: $line, axis: .vertical)
          .font(.title2.weight(.semibold))
          .lineLimit(3...10)
          .focused($isFocused)
      }
      .card()
    }
    .navigationTitle("Write a line")
    .onChange(of: line) { UserDefaults.standard.removeObject(forKey: LineDraft.revisionKey) }
    .onAppear { isFocused = line.isEmpty }
    .bottomAction {
      VStack(spacing: 8) {
        // Here and not in a keyboard toolbar: with a pinned button below the text, that toolbar
        // sends SwiftUI's layout into an endless loop on iOS 27.
        HStack {
          Text(draft.message)
            .font(.subheadline)
            .foregroundStyle(draft.isTooLong ? Phone.recordText : Studio.secondary)
          Spacer()
          if isFocused { TextButton(title: "Done") { isFocused = false } }
        }
        .frame(minHeight: 44)
        DockButton(title: "Continue") {
          isFocused = false
          let revision = UUID().uuidString
          UserDefaults.standard.set(revision, forKey: LineDraft.revisionKey)
          app.start(.line(draft.text), lineRevision: revision)
        }
        .disabled(!draft.isReady)
      }
    }
  }
}

/// A sentence to read, from 1 to 30 words.
struct LineDraft {
  static let key = "ichido.lineDraft"
  static let revisionKey = "ichido.lineRevision"

  static func clearIfSaved(_ draft: TakeDraft, defaults: UserDefaults = .standard) {
    guard let line = draft.newPractice?.line, let revision = draft.lineRevision,
      defaults.string(forKey: revisionKey) == revision,
      LineDraft(defaults.string(forKey: key) ?? "").text == line
    else { return }
    defaults.removeObject(forKey: key)
    defaults.removeObject(forKey: revisionKey)
  }

  static let limit = 30
  let text: String
  let words: Int

  init(_ line: String) {
    text = line.trimmingCharacters(in: .whitespacesAndNewlines)
    words = PracticeWords.count(text)
  }

  var isTooLong: Bool { words > Self.limit }
  var isReady: Bool { words > 0 && !isTooLong }

  var message: String {
    let extra = words - Self.limit
    if extra > 0 { return "Remove \(extra) \(extra == 1 ? "word" : "words") to continue" }
    return "\(words) of \(Self.limit) words"
  }
}
