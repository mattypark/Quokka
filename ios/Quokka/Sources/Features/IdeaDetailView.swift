import SwiftUI
import QuokkaDesign
import QuokkaEngine
import QuokkaImaging

/// The screen the product is actually for.
///
/// Everything else in Quokka exists to get a person here: a script they can copy, with the
/// videos that inspired it kept beside it. Two panes, the way a creator's notes app lays it
/// out: **Note** (the title, the hook, the script) and **Inspiration** (the videos it came
/// from, each with what worked in it). The videos also sit on the note, stacked in its corner,
/// so the script always reads as something made from them rather than a document with an
/// attachment.
struct IdeaDetailView: View {
    let ideaID: Int64

    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss

    @State private var idea: Idea?
    @State private var sources: [Item] = []
    @State private var status: [Int64: SourceStatus] = [:]
    @State private var playlists: [PlaylistSummary] = []
    @State private var pane: Pane = Self.launchPane
    @State private var copied = false
    @State private var attaching = false
    @State private var path = NavigationPath()
    @FocusState private var typing: IdeaField?

    private enum Pane: String, Hashable { case note, inspiration }

    /// Lets a screenshot run open a specific pane. DEBUG-only, so it cannot ship.
    private static var launchPane: Pane {
        #if DEBUG
        if let name = UserDefaults.standard.string(forKey: "quokkaIdeaPane"), let pane = Pane(rawValue: name) {
            return pane
        }
        #endif
        return .note
    }

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                topBar
                PillSwitch(
                    options: [(.note, "Note"), (.inspiration, "Inspiration")],
                    selection: $pane)
                    .padding(.bottom, Space.base)
                switch pane {
                case .note: note
                case .inspiration: inspiration
                }
            }
            // The videos sit ON the script, bottom-left, rather than above or beside it. Out of
            // the way while typing, when the keyboard has taken the room they would sit in.
            .overlay(alignment: .bottomLeading) {
                if pane == .note, !sources.isEmpty, typing == nil {
                    InspirationStack(items: sources, loader: state.loader) { pane = .inspiration }
                        .padding(.leading, Space.gutter)
                        .padding(.bottom, Space.base)
                        .transition(.opacity)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { toolbar }
            .background(Surface.canvas.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .quokkaRoutes()
        }
        .sheet(isPresented: $attaching, onDismiss: loadSources) {
            AttachVideoSheet(ideaID: ideaID, attached: Set(sources.compactMap(\.id)))
        }
        .task { load() }
        // A swipe down dismisses without the close button, and must not lose the script.
        .onDisappear(perform: save)
        // While a video is being read, look again every couple of seconds, so its breakdown
        // arrives on the Inspiration pane without anyone pulling to refresh.
        .task(id: status.values.contains(where: \.queued)) {
            while status.values.contains(where: \.queued), !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                loadSources()
            }
        }
    }

    // MARK: - Top

    private var topBar: some View {
        TopBar {
            CircleButton(icon: "xmark", label: "Close") { dismiss() }
        } center: {
            Text(previewTitle)
                .font(Type.nav)
                .tracking(Type.navTracking)
                .foregroundStyle(Label.primary)
                .lineLimit(1)
                .padding(.horizontal, Control.circle + Space.base)
        } trailing: {
            ShareLink(item: shareText) { CircleGlyph(icon: "square.and.arrow.up", ink: true) }
                .disabled(idea?.hasScript != true)
                .opacity(idea?.hasScript == true ? 1 : 0.35)
                .accessibilityLabel("Share the script")
        }
    }

    private var previewTitle: String {
        guard let title = idea?.title, !title.isEmpty else { return "Preview" }
        return "Preview: \(title)"
    }

    /// The note as it would be pasted anywhere else: the title, then the script.
    private var shareText: String {
        [idea?.title ?? "", idea?.body ?? ""]
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
    }

    // MARK: - Note

    private var note: some View {
        FadingScroll {
            VStack(alignment: .leading, spacing: Space.base) {
                HStack(alignment: .top, spacing: Space.base) {
                    TextField("Title", text: binding(\.title), axis: .vertical)
                        .font(Type.title(26))
                        .foregroundStyle(Label.primary)
                        .focused($typing, equals: .title)

                    // Copy sits with the title, not inside a share sheet. Copying the script is
                    // the point of the screen, so it is one tap and always visible.
                    if idea?.hasScript == true {
                        Button(action: copy) {
                            CircleGlyph(icon: copied ? "checkmark" : "doc.on.doc")
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel(copied ? "Copied" : "Copy script")
                    }
                }

                if idea?.isSample == true { sampleNote }
                if let hook = idea?.hook, !hook.isEmpty { hookBlock(hook) }

                ScriptEditor(text: binding(\.body), focus: $typing)
            }
            .padding(.horizontal, Space.gutter)
            // Clears the stacked videos, so the last line of script is never stuck under them.
            .padding(.bottom, sources.isEmpty ? Space.section : 220)
        }
    }

    /// Said plainly, next to the text it describes. Invented words presented as a real
    /// transcript would be the product lying; an obvious placeholder is scaffolding.
    private var sampleNote: some View {
        HStack(spacing: Space.snug) {
            Image(systemName: "exclamationmark.circle").font(.system(size: 12))
            Text("Sample text — not a transcript of this video").font(Type.caption)
        }
        .foregroundStyle(Label.primary)
        .padding(.horizontal, Space.base)
        .padding(.vertical, Space.snug)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Surface.field)
        .tileShape(.control, stroked: true)
    }

    /// The hook came out of a breakdown, so it wears the blue that means "this part analyses".
    private func hookBlock(_ hook: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Hook")
                .font(Type.captionEmphasis)
                .foregroundStyle(Sky.accent)
            Text(hook)
                .font(Type.bodyEmphasis)
                .foregroundStyle(Label.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Space.base)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Sky.tint, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
    }

    // MARK: - Inspiration

    private var inspiration: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: Space.base) {
                if sources.isEmpty {
                    EmptyNote(
                        title: "Nothing attached yet",
                        detail: "Attach the videos this idea came from, and what worked in each one sits here beside the script.")
                }
                ForEach(sources) { item in
                    if let id = item.id {
                        InspirationRow(
                            item: item,
                            status: status[id] ?? SourceStatus(),
                            loader: state.loader,
                            onTranscribe: {
                                state.requestTranscript(id)
                                loadSources()
                            },
                            onOpen: { path.append(Route.item(id)) })
                    }
                }
                Button { attaching = true } label: {
                    OutlinePill(title: "Attach a video", icon: "paperclip")
                }
                .buttonStyle(PressStyle())
                .padding(.top, Space.snug)
            }
            .padding(.horizontal, Space.gutter)
            .padding(.bottom, Space.section)
        }
    }

    // MARK: - Toolbar

    /// Only what the idea can actually hold: its videos, its playlist, and whether it got made.
    private var toolbar: some View {
        HStack(spacing: Space.snug) {
            Button { attaching = true } label: { ToolbarGlyph(icon: "paperclip") }
                .accessibilityLabel("Attach a video")

            Menu {
                Picker("Playlist", selection: playlistSelection) {
                    Text("No playlist").tag(Int64?.none)
                    ForEach(playlists) { playlist in
                        Text(playlist.name).tag(playlist.id)
                    }
                }
            } label: {
                ToolbarGlyph(icon: "rectangle.stack")
            }
            .accessibilityLabel("Playlist")

            Menu {
                Picker("Status", selection: statusSelection) {
                    Text("To do").tag(Idea.Status.todo)
                    Text("Completed").tag(Idea.Status.completed)
                    Text("Skipped").tag(Idea.Status.skipped)
                }
            } label: {
                ToolbarGlyph(icon: idea?.status == .completed ? "checkmark.circle.fill" : "checkmark.circle")
            }
            .accessibilityLabel("Status")

            Spacer(minLength: 0)

            if typing != nil {
                Button { typing = nil } label: { ToolbarGlyph(icon: "keyboard.chevron.compact.down") }
                    .accessibilityLabel("Done typing")
            }
        }
        .buttonStyle(PressStyle())
        .padding(.horizontal, Space.base)
        .frame(height: 52)
        .background(Surface.canvas)
    }

    private var playlistSelection: Binding<Int64?> {
        Binding(
            get: { idea?.playlistID },
            set: { id in
                idea?.playlistID = id
                save()
                Haptics.shared.tick()
            })
    }

    private var statusSelection: Binding<Idea.Status> {
        Binding(
            get: { idea?.status ?? .todo },
            set: { next in
                idea?.status = next
                state.setStatus(next, forIdea: ideaID)
                Haptics.shared.tick()
            })
    }

    // MARK: - Work

    private func binding(_ field: WritableKeyPath<Idea, String>) -> Binding<String> {
        Binding(
            get: { idea?[keyPath: field] ?? "" },
            set: { idea?[keyPath: field] = $0 })
    }

    private func load() {
        idea = state.idea(id: ideaID)
        playlists = state.playlists()
        loadSources()
    }

    /// Re-reads the videos and what is known about each, without touching the note -- which
    /// may hold typing that has not been saved yet.
    private func loadSources() {
        sources = state.sources(forIdea: ideaID)
        status = Dictionary(uniqueKeysWithValues: sources.compactMap { item in
            item.id.map { id in
                (id, SourceStatus(
                    breakdown: state.breakdown(forItem: id),
                    queued: state.isTranscriptQueued(id),
                    failure: state.transcriptFailure(id)))
            }
        })
    }

    private func save() {
        guard let idea else { return }
        state.save(idea)
    }

    private func copy() {
        guard let body = idea?.body, !body.isEmpty else { return }
        UIPasteboard.general.string = body
        Haptics.shared.saved()
        withAnimation(Motion.respecting(.easeOut(duration: 0.15))) { copied = true }
        // Reverts rather than staying ticked, so the control reads as an action that happened
        // rather than as a state the screen is now in.
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(Motion.respecting(.easeOut(duration: 0.2))) { copied = false }
        }
    }
}

/// The script itself.
///
/// Editable from the moment the idea exists. Whether the words arrived from a transcript or
/// were typed by hand, it is the same field on the same screen -- which is the degradation
/// decision made once, in the right place, rather than as two code paths.
private struct ScriptEditor: View {
    @Binding var text: String
    var focus: FocusState<IdeaField?>.Binding

    var body: some View {
        ZStack(alignment: .topLeading) {
            if text.isEmpty {
                Text("Write the script, or paste one in.")
                    .font(Type.body)
                    .foregroundStyle(Label.dim)
                    .padding(.top, 8)
                    .padding(.leading, 5)
                    .allowsHitTesting(false)
            }
            TextEditor(text: $text)
                .font(Type.body)
                .foregroundStyle(Label.primary)
                .lineSpacing(3)
                .scrollContentBackground(.hidden)
                .scrollDisabled(true)
                .frame(minHeight: 320)
                .focused(focus, equals: .script)
        }
    }
}

/// The two places on a note that take typing.
private enum IdeaField: Hashable { case title, script }
