import SwiftUI
import QuokkaDesign
import QuokkaEngine
import QuokkaImaging

/// What is known about one of an idea's videos: its breakdown if it has words, or where the
/// words are.
struct SourceStatus {
    var breakdown: Breakdown?
    var queued = false
    var failure: String?
}

/// The videos an idea came from, stacked on the note's bottom-left corner: the newest whole,
/// up to two more fanned out behind it. A tap opens the Inspiration pane.
struct InspirationStack: View {
    let items: [Item]
    let loader: ThumbnailLoader?
    let onOpen: () -> Void

    private static let size = CGSize(width: 112, height: 160)

    var body: some View {
        let shown = Array(items.prefix(3).enumerated())
        Button(action: onOpen) {
            ZStack(alignment: .bottomLeading) {
                ForEach(shown.reversed(), id: \.element.id) { index, item in
                    ItemTile(item: item, loader: loader)
                        .frame(width: Self.size.width, height: Self.size.height)
                        .clipShape(RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                                .stroke(Ink.white, lineWidth: 2))
                        .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
                        .rotationEffect(.degrees(Double(index) * 5), anchor: .bottomLeading)
                        .offset(x: CGFloat(index) * 12)
                }
            }
            .overlay(alignment: .topTrailing) {
                if items.count > 1 {
                    Text("\(items.count)")
                        .font(Type.badge)
                        .foregroundStyle(Label.onInverse)
                        .frame(minWidth: 22, minHeight: 22)
                        .background(Surface.inverse, in: Capsule())
                        .offset(x: 8, y: -8)
                }
            }
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(items.count == 1 ? "The video this came from" : "\(items.count) videos this came from")
    }
}

/// One video on the Inspiration pane: its picture, whose it is, and what worked in it -- or,
/// until it has words, the one thing to do about that.
struct InspirationRow: View {
    let item: Item
    let status: SourceStatus
    let loader: ThumbnailLoader?
    let onTranscribe: () -> Void
    let onOpen: () -> Void

    var body: some View {
        Card(padding: Space.base) {
            VStack(alignment: .leading, spacing: Space.base) {
                Button(action: onOpen) {
                    HStack(alignment: .top, spacing: Space.base) {
                        ItemTile(item: item, loader: loader)
                            .frame(width: 72, height: 100)
                            .clipShape(RoundedRectangle(cornerRadius: Radius.tile, style: .continuous))

                        VStack(alignment: .leading, spacing: 6) {
                            Text(item.author ?? item.title ?? item.platform.displayName)
                                .font(Type.bodyEmphasis)
                                .foregroundStyle(Label.primary)
                                .lineLimit(1)
                            Text("\(item.platform.displayName) · saved \(item.savedAt.formatted(.dateTime.month(.abbreviated).day()))")
                                .font(Type.caption)
                                .foregroundStyle(Label.secondary)
                            if let breakdown = status.breakdown {
                                Text("“\(breakdown.hook.text)”")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Label.primary)
                                    .lineLimit(3)
                                    .multilineTextAlignment(.leading)
                                CheckDots(checks: breakdown.checks)
                            } else {
                                Text(waitingLine)
                                    .font(Type.caption)
                                    .foregroundStyle(status.queued ? Sky.accent : Label.secondary)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Label.dim)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens its breakdown")

                if status.breakdown == nil, !status.queued, status.failure == nil {
                    Button(action: onTranscribe) {
                        FilledPill(title: "Transcribe", icon: "waveform")
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
    }

    private var waitingLine: String {
        if status.queued { return "Reading the audio…" }
        // The ladder's own sentence, verbatim: an instruction, written to be shown as is.
        if let failure = status.failure { return failure }
        return "No words yet. Transcribe it to see what worked."
    }
}

/// An icon on the idea's bottom bar -- plain, with a full-size hit area.
struct ToolbarGlyph: View {
    let icon: String

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(Label.primary)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }
}

/// Picks saves to attach to an idea.
///
/// Without a query it shows the library newest first, paging as it goes; with one, it searches
/// every save by word -- so the one video meant is findable at a hundred thousand rows.
struct AttachVideoSheet: View {
    let ideaID: Int64
    let attached: Set<Int64>

    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var results: [Item] = []
    @State private var added: Set<Int64> = []

    private var shown: [Item] { query.isEmpty ? state.items : results }

    var body: some View {
        NavigationStack {
            ScrollView {
                if shown.isEmpty {
                    EmptyNote(
                        title: query.isEmpty ? "Nothing saved yet" : "No saves match",
                        detail: query.isEmpty ? "Share a video into Quokka and it shows up here." : nil)
                } else {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: Grid.gutter), count: 3),
                        spacing: Grid.gutter
                    ) {
                        ForEach(shown) { item in
                            cell(item)
                                .onAppear {
                                    if query.isEmpty, item.id == state.items.last?.id { state.loadMore() }
                                }
                        }
                    }
                    .padding(Grid.margin)
                }
            }
            .background(Surface.canvas)
            .searchable(text: $query, prompt: "Search your saves")
            .navigationTitle("Attach a video")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.font(Type.control)
                }
            }
        }
        .tint(Label.primary)
        // A short pause after the last keystroke, so a word is searched once rather than once
        // per letter.
        .task(id: query) {
            guard !query.isEmpty else { return }
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            results = state.search(text: query)
        }
    }

    private func cell(_ item: Item) -> some View {
        let id = item.id
        let isIn = id.map { attached.contains($0) || added.contains($0) } ?? false
        return Button {
            guard let id, !isIn else { return }
            state.addSource(itemID: id, toIdea: ideaID)
            added.insert(id)
            Haptics.shared.saved()
        } label: {
            Color.clear
                .aspectRatio(3 / 4, contentMode: .fit)
                .overlay { ItemTile(item: item, loader: state.loader) }
                .clipShape(RoundedRectangle(cornerRadius: Radius.tile, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    if isIn {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(Ink.white, Sky.accent)
                            .padding(6)
                    }
                }
                .opacity(isIn ? 0.6 : 1)
        }
        .buttonStyle(PressStyle())
        .disabled(isIn)
        .accessibilityLabel(item.author ?? item.title ?? item.platform.displayName)
        .accessibilityAddTraits(isIn ? .isSelected : [])
    }
}
