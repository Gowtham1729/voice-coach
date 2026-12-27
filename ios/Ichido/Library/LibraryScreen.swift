import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// Every practice, newest activity first.
struct LibraryScreen: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  @AppStorage(LibraryWords.key) private var hidesWords = false
  @AppStorage(AutoTitlePreference.storageKey) private var namesPractices = false
  @State private var confirmsShowWords = false
  @State private var query = ""
  @State private var filter = PracticeListFilter.all
  @State private var renaming: CoachingSession?
  @State private var deleting: CoachingSession?
  @State private var recoveryFailed = false

  var body: some View {
    let practices = model.libraryPractices(
      filter: filter, query: query, hidesWords: hidesWords)
    StudioList {
      if !model.libraryLoadFailed,
        !model.sessions.isEmpty || !app.recorder.drafts.isEmpty || hidesWords || namesPractices
      {
        Section { searchRow }
      }
      if model.store.lastLoadSkippedTakeCount > 0 {
        Section {
          Label(
            "Some recordings couldn’t be read. They are still on this iPhone.",
            systemImage: "exclamationmark.triangle"
          )
          .font(.subheadline)
        }
      }
      unsaved
      if practices.isEmpty {
        empty
      } else {
        ForEach(LibraryDay.grouped(practices), id: \.day) { group in
          Section {
            ForEach(group.practices) { row($0, day: group.day) }
          } header: {
            Eyebrow(group.day.title)
          }
        }
      }
    }
    .navigationTitle("Library")
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Button("Settings", systemImage: "gearshape") { app.path.append(.settings) }
      }
    }
    .bottomAction {
      VStack(spacing: 8) {
        if let id = app.archivedID { ArchiveUndo(id: id).id(id) }
        Button {
          app.path.append(.newPractice)
        } label: {
          Label("New practice", systemImage: "plus").fontWeight(.semibold)
            .frame(maxWidth: .infinity)
        }
        .mainAction()
      }
    }
    .alert("Show words in Library?", isPresented: $confirmsShowWords) {
      Button("Show words") { hidesWords = false }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text(
        "Practice names can include words you said or wrote. You can’t hide them across the Library again. Words hidden in individual practices stay hidden."
      )
    }
    .modifier(PracticeQuestions(renaming: $renaming, deleting: $deleting))
  }

  // MARK: - Finding

  private var searchRow: some View {
    HStack(spacing: 12) {
      Image(systemName: "magnifyingglass").foregroundStyle(Studio.secondary)
        .accessibilityHidden(true)
      TextField("Search practices", text: $query)
        .submitLabel(.search)
        .autocorrectionDisabled()
      if !query.isEmpty {
        Button("Clear search", systemImage: "xmark.circle.fill") { query = "" }
          .labelStyle(.iconOnly).foregroundStyle(Studio.secondary)
          .frame(minWidth: 44, minHeight: 44)
      }
      Menu {
        Picker("Show", selection: $filter) {
          ForEach(PracticeListFilter.allCases) { filter in
            Label(filter.title, systemImage: filter.symbol).tag(filter)
          }
        }
        if hidesWords || namesPractices {
          Divider()
          if hidesWords {
            Button("Show words in Library…", systemImage: "eye") { confirmsShowWords = true }
          }
          if namesPractices {
            Button("Stop naming practices from transcripts", systemImage: "text.badge.minus") {
              namesPractices = false
            }
          }
        }
      } label: {
        Label(
          filter == .all ? "Filter" : filter.title,
          systemImage: filter == .all
            ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill"
        )
        .fontWeight(.medium)
        .lineLimit(1).minimumScaleFactor(0.6)
        .frame(minHeight: 44)
      }
      .dynamicTypeSize(...DynamicTypeSize.accessibility1)
      .accessibilityLabel("Filter, \(filter.title)")
    }
    .buttonStyle(.plain)
    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
  }

  @ViewBuilder
  private var unsaved: some View {
    let drafts = app.recorder.drafts
    if app.recorder.needsRecoveryRetry {
      Section("Recording recovery") {
        Text("Some drafts couldn’t be opened. Ichido kept the files on this iPhone.")
        Button("Retry recovery") {
          app.recorder.recoverDrafts()
          recoveryFailed = app.recorder.needsRecoveryRetry
        }
        .alert("Some drafts still can’t be opened", isPresented: $recoveryFailed) {
          Button("OK", role: .cancel) {}
        } message: {
          Text("The files are still on this iPhone. You can try again later.")
        }
      }
    }
    if !drafts.isEmpty {
      Section {
        ForEach(drafts) { draft in
          LinkRow(
            title: "Resume saving", detail: detail(draft), symbol: "exclamationmark.triangle"
          ) { app.resume(draft) }
        }
      } header: {
        Eyebrow("Not saved yet")
      }
    }
  }

  private func detail(_ draft: TakeDraft) -> String {
    let time = draft.createdAt.formatted(date: .abbreviated, time: .shortened)
    guard let session = model.sessions.first(where: { $0.id == draft.sessionID }) else {
      return "New practice · \(time)"
    }
    return "\(model.safeTitle(of: session, inLibrary: true)) · \(time)"
  }

  // MARK: - Rows

  private func row(_ session: CoachingSession, day: LibraryDay) -> some View {
    LinkRow(
      title: model.safeTitle(of: session, inLibrary: true), detail: detail(session, day: day),
      symbol: symbol(session)
    ) { app.open(session.id) }
    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
      if model.canModifySession(session.id) {
        Button("Delete", systemImage: "trash") { deleting = session }.tint(Phone.record)
        archiveButton(session).tint(.gray)
      }
    }
    .contextMenu {
      // While its words are hidden a practice shows its number, whatever its name is.
      if !session.hidesWords {
        Button("Rename", systemImage: "pencil") { renaming = session }
      }
      archiveButton(session).disabled(!model.canModifySession(session.id))
      Button("Delete practice…", systemImage: "trash", role: .destructive) { deleting = session }
        .tint(Phone.recordText)
        .disabled(!model.canModifySession(session.id))
    }
  }

  private func archiveButton(_ session: CoachingSession) -> some View {
    Button(
      session.archived ? "Restore" : "Archive",
      systemImage: session.archived ? "tray.and.arrow.up" : "archivebox"
    ) {
      if session.archived { app.restore(session.id) } else { app.archive(session.id) }
    }
  }

  private func symbol(_ session: CoachingSession) -> String {
    if session.hidesWords { return "eye.slash" }
    if session.isMimic { return "waveform" }
    return session.prompt.isEmpty ? "mic" : "square.and.pencil"
  }

  private func detail(_ session: CoachingSession, day: LibraryDay) -> String {
    let time =
      day == .today || day == .yesterday
      ? session.updatedAt.formatted(date: .omitted, time: .shortened)
      : session.updatedAt.formatted(.dateTime.day().month(.abbreviated))
    let takes =
      switch session.takeCount {
      case 0: "Ready to record"
      case 1: "1 recording"
      default: "\(session.takeCount) recordings"
      }
    let kind =
      session.hidesWords
      ? "Words hidden"
      : session.isMimic ? "Reference" : session.prompt.isEmpty ? "Free speech" : "Written line"
    return "\(time) · \(takes) · \(kind)"
  }

  // MARK: - Nothing to show

  @ViewBuilder
  private var empty: some View {
    let isSearching = !query.trimmingCharacters(in: .whitespaces).isEmpty
    if model.libraryLoadFailed {
      message(
        "Your practices couldn’t be opened", "The files are untouched. Quit and reopen Ichido.")
    } else if isSearching {
      message("No practices found", "Try another word.") {
        TextButton(title: "Clear search") { query = "" }
        if filter != .all { TextButton(title: "Reset filter") { filter = .all } }
      }
    } else if filter != .all {
      message(
        filter == .archived ? "Nothing archived" : "No practices with a reference",
        filter == .archived
          ? "Archive a practice to hide it without deleting it."
          : "Start one from a clip you want to sound like."
      ) { TextButton(title: "Reset filter") { filter = .all } }
    } else if app.recorder.needsRecoveryRetry {
      EmptyView()
    } else if model.sessions.isEmpty, !hidesWords, app.recorder.drafts.isEmpty {
      firstPractice
    } else if app.recorder.drafts.isEmpty {
      message("No practices here", "Tap New practice to start one.") {
        if model.sessions.contains(where: \.archived) {
          TextButton(title: "Show archived") { filter = .archived }
        }
      }
    }
  }

  private func message<Actions: View>(
    _ title: String, _ text: String, @ViewBuilder actions: () -> Actions = { EmptyView() }
  ) -> some View {
    Section {
      VStack(alignment: .leading, spacing: 8) {
        Text(title).font(.title3.weight(.semibold))
        Text(text).foregroundStyle(Studio.secondary)
        actions()
      }
      .buttonStyle(.plain)
      .padding(.vertical, 8)
    }
  }

  /// Explains a reference and a take with the sentence it opens.
  private var firstPractice: some View {
    Section {
      VStack(alignment: .leading, spacing: 14) {
        Label {
          Text("Your first practice").font(.title3.weight(.semibold))
        } icon: {
          Image(systemName: "waveform").font(.title2).foregroundStyle(Studio.accent)
        }
        Text(
          "Play the sample sentence, then record yourself. Listen to both and try one change."
        )
        .foregroundStyle(Studio.secondary)
        Divider()
        Text(SamplePractice.text).font(.title3.weight(.semibold))
        Text("English · Synthetic voice").font(.subheadline).foregroundStyle(Studio.secondary)
        Button(action: app.openSample) {
          HStack(spacing: 10) {
            if model.isAnalyzing { ProgressView() } else { Image(systemName: "waveform") }
            Text("Try the sample").fontWeight(.medium)
          }
          .foregroundStyle(Studio.accent)
          .padding(.horizontal, 18)
          .frame(minHeight: 44)
          .background(Phone.soft, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!model.canRecordTake)
      }
      .padding(.vertical, 8)
    } footer: {
      Footnote("Recordings stay on this iPhone.")
    }
  }
}

/// Offers to take back the last archive for five seconds, longer while an assistive technology is
/// on the button.
private struct ArchiveUndo: View {
  @Environment(AppState.self) private var app
  let id: UUID
  @AccessibilityFocusState private var isFocused: Bool

  var body: some View {
    HStack {
      Text("Practice archived")
      Spacer()
      TextButton(title: "Undo", symbol: "arrow.uturn.backward") { app.restore(id) }
        .accessibilityFocused($isFocused)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 2)
    .studioCard(cornerRadius: Phone.cardRadius)
    .task {
      AccessibilityNotification.Announcement("Practice archived. Undo is available.").post()
      var left = 5.0
      while left > 0 {
        try? await Task.sleep(for: .milliseconds(250))
        if Task.isCancelled { return }
        if !isFocused { left -= 0.25 }
      }
      if app.archivedID == id { app.archivedID = nil }
    }
  }
}

/// The heading a practice is listed under.
enum LibraryDay: CaseIterable {
  case today, yesterday, week, earlier

  var title: String {
    switch self {
    case .today: "Today"
    case .yesterday: "Yesterday"
    case .week: "Previous 7 days"
    case .earlier: "Earlier"
    }
  }

  static func grouped(
    _ practices: [CoachingSession], now: Date = Date(), calendar: Calendar = .current
  ) -> [(day: LibraryDay, practices: [CoachingSession])] {
    let groups = Dictionary(grouping: practices) { day($0.updatedAt, now: now, calendar: calendar) }
    return allCases.compactMap { day in groups[day].map { (day, $0) } }
  }

  private static func day(_ date: Date, now: Date, calendar: Calendar) -> LibraryDay {
    let days =
      calendar.dateComponents(
        [.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)
      ).day ?? 0
    return switch days {
    case ...0: .today
    case 1: .yesterday
    case 2...7: .week
    default: .earlier
    }
  }
}
