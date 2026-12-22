import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// Every practice once, newest activity first, the same list as the Mac app.
struct LibraryScreen: View {
  @EnvironmentObject private var model: AppModel
  @AppStorage("voiceCoach.confirmBeforeDelete") private var confirmBeforeDelete = true
  @AppStorage("voiceCoach.hideTranscriptSnippets") private var hideTranscriptSnippets = false
  @State private var search = ""
  @State private var renaming: CoachingSession?
  @State private var deleting: CoachingSession?
  let onNew: () -> Void

  var body: some View {
    let practices = PracticeCatalog.practices(
      from: model.sessions, filter: model.listFilter, query: search)
    NavigationStack {
      StudioList {
        ForEach(PracticeCatalog.grouped(practices), id: \.group) { entry in
          Section(entry.group.title) {
            ForEach(entry.sessions) { row($0) }
          }
        }
      }
      .overlay { if practices.isEmpty { emptyState } }
      .navigationTitle(model.listFilter == .all ? "Library" : model.listFilter.title)
      .searchable(text: $search, prompt: "Search practices")
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Menu {
            Picker("Show", selection: $model.listFilter) {
              ForEach(PracticeListFilter.allCases) { filter in
                Label(filter.title, systemImage: filter.symbol).tag(filter)
              }
            }
          } label: {
            Label(
              "Filter",
              systemImage: model.listFilter == .all
                ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill")
          }
        }
      }
      .navigationDestination(isPresented: openPractice) { WorkspaceScreen() }
      .modifier(PracticeDialogs(renaming: $renaming, deleting: $deleting))
    }
  }

  /// The model decides which practice is open. Choosing a clip from it keeps it underneath.
  private var openPractice: Binding<Bool> {
    Binding(
      get: {
        model.destination.isWorkspace
          || (model.destination == .mimicStart && model.destinationBeforeCreate.isWorkspace)
      },
      set: { shown in
        guard !shown, model.destination.isWorkspace else { return }
        model.navigate(to: model.listFilter == .withReference ? .mimics : .library)
      })
  }

  private func row(_ session: CoachingSession) -> some View {
    Button {
      model.resumeSession(session.id)
    } label: {
      PhonePracticeRow(session: session, snippet: snippet(for: session))
    }
    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
      Button("Delete", systemImage: "trash") { delete(session) }.tint(.red)
      ArchiveButton(session: session).tint(.gray)
    }
    .contextMenu {
      Button("Rename…", systemImage: "pencil") { renaming = session }
      ArchiveButton(session: session)
      Button("Delete practice…", systemImage: "trash", role: .destructive) { delete(session) }
    }
  }

  private func delete(_ session: CoachingSession) {
    if confirmBeforeDelete { deleting = session } else { model.deleteSession(session.id) }
  }

  private func snippet(for session: CoachingSession) -> String? {
    guard !hideTranscriptSnippets else { return nil }
    let text =
      session.latestTake?.transcription?.text
      ?? session.mimicReference?.take.transcription?.text ?? session.prompt
    // A practice named after its own words would only repeat them here.
    guard !text.isEmpty, !text.hasPrefix(PracticeCatalog.title(of: session)) else { return nil }
    return text
  }

  @ViewBuilder
  private var emptyState: some View {
    if !search.trimmingCharacters(in: .whitespaces).isEmpty {
      ContentUnavailableView.search(text: search)
    } else if model.listFilter == .archived {
      ContentUnavailableView(
        "Nothing archived", systemImage: "archivebox",
        description: Text("Archive a practice to hide it without deleting it."))
    } else {
      ContentUnavailableView {
        Label(
          model.listFilter == .all ? "No practices yet" : "No practices with a reference",
          systemImage: "waveform")
      } description: {
        Text("Pick a clip you want to sound like, or record your own words.")
      } actions: {
        Button("New practice", action: onNew).mainAction()
      }
    }
  }
}

private struct PhonePracticeRow: View {
  let session: CoachingSession
  let snippet: String?

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 14) {
      Image(systemName: session.isMimic ? "waveform.path" : "waveform")
        .foregroundStyle(Studio.accent)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .frame(width: 24)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 3) {
        Text(PracticeCatalog.title(of: session))
          .font(.body.weight(.medium))
          .foregroundStyle(Studio.ink)
          .lineLimit(2)
        if let snippet {
          Text(snippet).font(.subheadline).foregroundStyle(Studio.secondary).lineLimit(1)
        }
        Text("\(dateText) · \(PracticeCatalog.detail(of: session))")
          .font(.footnote)
          .foregroundStyle(Studio.secondary)
      }
      .multilineTextAlignment(.leading)
      Spacer(minLength: 0)
    }
    .padding(.vertical, 4)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }

  private var dateText: String {
    Calendar.current.isDateInToday(session.updatedAt)
      ? session.updatedAt.formatted(date: .omitted, time: .shortened)
      : session.updatedAt.formatted(.dateTime.day().month(.abbreviated))
  }
}

struct ArchiveButton: View {
  @EnvironmentObject private var model: AppModel
  let session: CoachingSession

  var body: some View {
    Button(
      session.archived ? "Restore" : "Archive",
      systemImage: session.archived ? "tray.and.arrow.up" : "archivebox"
    ) {
      model.archiveSession(session.id, archived: !session.archived)
    }
  }
}

/// Rename and delete questions, shared by the list and the open practice.
struct PracticeDialogs: ViewModifier {
  @EnvironmentObject private var model: AppModel
  @Binding var renaming: CoachingSession?
  @Binding var deleting: CoachingSession?
  @State private var name = ""

  func body(content: Content) -> some View {
    content
      .onChange(of: renaming?.id) { if let renaming { name = PracticeCatalog.title(of: renaming) } }
      .alert(
        "Rename practice",
        isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } }),
        presenting: renaming
      ) { session in
        TextField("Name", text: $name)
        Button("Cancel", role: .cancel) {}
        Button("Rename") { model.renameSession(session.id, to: name) }
      }
      .alert(
        "Delete practice?",
        isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
        presenting: deleting
      ) { session in
        Button("Delete", role: .destructive) { model.deleteSession(session.id) }
        Button("Cancel", role: .cancel) {}
      } message: { session in
        Text(
          "This deletes “\(PracticeCatalog.title(of: session))” with all its recordings, transcripts and analysis. You can’t undo this."
        )
      }
  }
}
