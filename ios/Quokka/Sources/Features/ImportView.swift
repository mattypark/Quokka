import SwiftUI
import UniformTypeIdentifiers
import QuokkaDesign
import QuokkaEngine

/// Bringing an Instagram history into Quokka.
///
/// The one screen a person uses once and never returns to, so the instructions mirror
/// Instagram's own screens word for word and each step is one thing to tap. Then: choose the
/// export, choose which conversation, import.
struct ImportView: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss

    @State private var picking = false
    @State private var root: URL?
    @State private var contents: ExportScanner.Contents?
    @State private var selectedThread: InstagramExport.Thread?
    @State private var includeSaved = true
    @State private var includeLiked = true
    @State private var scanning = false
    @State private var importing = false
    @State private var result: ImportResult?

    struct ImportResult { let found: Int; let added: Int }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.loose) {
                    if let result {
                        summary(result)
                    } else if importing {
                        importingState
                    } else if scanning {
                        scanningState
                    } else if let contents {
                        chooser(contents)
                    } else {
                        instructions
                    }
                }
                .padding(Space.roomy)
            }
            .background(Surface.canvas)
            .navigationTitle("Import")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Surface.canvas, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }.font(Type.control)
                }
            }
        }
        .tint(Label.primary)
        .fileImporter(
            isPresented: $picking,
            // The .zip Meta actually hands you, or the folder if you already expanded it.
            // ExportScanner reads either, so whichever one is in Files is the right one --
            // and nobody has to find "Uncompress" in a context menu first.
            allowedContentTypes: [.zip, .folder],
            allowsMultipleSelection: false
        ) { outcome in
            guard case .success(let urls) = outcome, let picked = urls.first else { return }
            root = picked
            scan(picked)
        }
    }

    // MARK: - Steps

    private var instructions: some View {
        VStack(alignment: .leading, spacing: Space.loose) {
            VStack(alignment: .leading, spacing: Space.snug) {
                Text("Bring in your Instagram")
                    .font(Type.title(24))
                    .foregroundStyle(Label.primary)
                Text("Instagram can make you a file of everything you’ve saved, liked and sent yourself. Quokka reads that file. It never signs in to Instagram and never sees your password.")
                    .font(Type.body)
                    .foregroundStyle(Label.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            StepCard(number: 1, title: "Ask Instagram for the file") {
                StepLine(text: "Instagram → your profile → ☰ → **Accounts Center**")
                StepLine(text: "**Your information and permissions** → **Export your information** → **Create export**")
                StepLine(text: "Pick your account, then **Export to device**")
            }

            StepCard(number: 2, title: "Set it up like this") {
                VStack(spacing: 0) {
                    SettingRow(name: "Customize information", value: "All available information")
                    SettingRow(name: "Date range", value: "All time")
                    SettingRow(name: "Format", value: "JSON", note: "Not HTML. Quokka can’t read HTML.")
                    SettingRow(name: "Media quality", value: "Low", note: "A much smaller download.", last: true)
                }
                StepLine(text: "Tap **Start export** and enter your password.")
            }

            StepCard(number: 3, title: "Download it when it’s ready") {
                StepLine(text: "Instagram emails you, usually within a few hours. A big account can take a day or more.")
                StepLine(text: "Go back to **Export your information**, tap **Download**, and save the .zip to Files. The download lasts 4 days.")
            }

            StepCard(number: 4, title: "Bring it here") {
                StepLine(text: "Tap below and pick the .zip. No need to unzip it.")
            }

            Button {
                picking = true
            } label: {
                FilledPill(title: scanning ? "Reading…" : "Choose the .zip", icon: "doc.zipper", tone: .ink)
            }
            .buttonStyle(PressStyle())
            .disabled(scanning)
        }
    }

    /// Scanning an export walks thousands of files and takes real seconds, so it gets a
    /// character rather than a spinner. A spinner says the system is busy; this says something
    /// is being worked through, which is what is actually happening.
    private var scanningState: some View {
        VStack(spacing: Space.base) {
            Text("reading your export…")
                .font(Type.body)
                .foregroundStyle(Label.secondary)
            Text("This can take a minute on a big one.")
                .font(Type.caption)
                .foregroundStyle(Label.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.chapter)
    }

    private var importingState: some View {
        VStack(spacing: Space.base) {
            Text("bringing them in…")
                .font(Type.body)
                .foregroundStyle(Label.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.chapter)
    }

    @ViewBuilder
    private func chooser(_ contents: ExportScanner.Contents) -> some View {
        VStack(alignment: .leading, spacing: Space.roomy) {
            Text(contents.threads.isEmpty ? "What to bring in" : "Which conversation?")
                .font(Type.title(24))
                .foregroundStyle(Label.primary)

            if contents.isEmpty {
                // Not "your account is empty": nearly always the wrong file, or an HTML export.
                Text("Nothing Quokka can read was in there. Pick the .zip Instagram sent you, and check its format was JSON, not HTML.")
                    .font(Type.body)
                    .foregroundStyle(Label.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button { picking = true } label: {
                    FilledPill(title: "Choose another file", icon: "doc.zipper", tone: .ink)
                }
                .buttonStyle(PressStyle())
            } else {
                if !contents.threads.isEmpty {
                    Text("Sorted by how many posts each holds. The account you send reels to is almost certainly at the top.")
                        .font(Type.caption)
                        .foregroundStyle(Label.secondary)

                    VStack(spacing: Space.tight) {
                        ForEach(contents.threads.prefix(12)) { thread in
                            ThreadRow(thread: thread, selected: selectedThread?.id == thread.id) {
                                selectedThread = selectedThread?.id == thread.id ? nil : thread
                            }
                        }
                    }
                }

                // Shown whenever there is something in them, conversations or not: an export
                // without DMs still has Saved and Liked worth bringing in.
                if contents.savedCount > 0 {
                    Toggle(isOn: $includeSaved) {
                        Text("Also import Saved (\(contents.savedCount))").font(Type.body)
                    }
                }
                if contents.likedCount > 0 {
                    Toggle(isOn: $includeLiked) {
                        Text("Also import Liked (\(contents.likedCount))").font(Type.body)
                    }
                }
            }

            if !contents.isEmpty {
                Button {
                    runImport()
                } label: {
                    Text(importing ? "Importing…" : "Import")
                        .font(Type.control)
                        .foregroundStyle(Label.onInverse)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Space.base)
                        .background(Label.primary, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
                }
                .disabled(importing || (selectedThread == nil && !includeSaved && !includeLiked))
            }
        }
        .tint(Label.primary)
    }

    private func summary(_ result: ImportResult) -> some View {
        VStack(alignment: .leading, spacing: Space.base) {
            Text("Done")
                .font(Type.title(24))
                .foregroundStyle(Label.primary)
            // Both numbers, always. "3,412 added" alone reads as a loss when an export holds
            // 4,600 posts; the gap is duplicates the library already had, which is the system
            // working rather than failing.
            Text("\(result.found) posts found, \(result.added) added.")
                .font(Type.body)
                .foregroundStyle(Label.secondary)
            if result.found > result.added {
                Text("\(result.found - result.added) were already in your library — the same reel usually turns up in a DM, in Saved and in Liked.")
                    .font(Type.caption)
                    .foregroundStyle(Label.tertiary)
            }
            Button("Done") { dismiss() }
                .font(Type.control)
                .padding(.top, Space.base)
        }
    }

    // MARK: - Work

    private func scan(_ url: URL) {
        scanning = true
        Task.detached(priority: .userInitiated) {
            let found = ExportScanner().scan(root: url)
            await MainActor.run {
                contents = found
                selectedThread = found.threads.first
                scanning = false
            }
        }
    }

    private func runImport() {
        guard let root, let contents else { return }
        importing = true
        let account = selectedThread?.title
        let saved = includeSaved
        let liked = includeLiked

        Task.detached(priority: .userInitiated) {
            let shares = ExportScanner().shares(
                from: contents, root: root, account: account, includeSaved: saved, includeLiked: liked
            )
            let items = InstagramExport.items(from: shares)
            let added = await state.importItems(items)
            await MainActor.run {
                result = ImportResult(found: items.count, added: added)
                importing = false
            }
        }
    }
}

/// One numbered step: a black numeral, what it achieves, then the taps.
private struct StepCard<Content: View>: View {
    let number: Int
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        Card(padding: Space.roomy) {
            VStack(alignment: .leading, spacing: Space.base) {
                HStack(spacing: Space.snug) {
                    Text("\(number)")
                        .font(Type.meta(13))
                        .foregroundStyle(Label.onInverse)
                        .frame(width: 24, height: 24)
                        .background(Surface.inverse, in: Circle())
                    Text(title)
                        .font(Type.bodyEmphasis)
                        .foregroundStyle(Label.primary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                content
            }
        }
    }
}

/// One tap or one fact, with Instagram's own words in bold so they can be matched on its screen.
private struct StepLine: View {
    let text: String

    var body: some View {
        Text(.init(text))
            .font(Type.body)
            .foregroundStyle(Label.primary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A row laid out the way Instagram lays out the export's settings: its name, then what to set.
private struct SettingRow: View {
    let name: String
    let value: String
    var note: String?
    var last = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: Space.base) {
                Text(name)
                    .font(Type.body)
                    .foregroundStyle(Label.secondary)
                Spacer(minLength: Space.snug)
                Text(value)
                    .font(Type.bodyEmphasis)
                    .foregroundStyle(Label.primary)
                    .multilineTextAlignment(.trailing)
            }
            if let note {
                Text(note)
                    .font(Type.caption)
                    .foregroundStyle(Label.tertiary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(.vertical, Space.base)
        .overlay(alignment: .bottom) {
            if !last { Rectangle().fill(Surface.hairline).frame(height: Stroke.thin) }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ThreadRow: View {
    let thread: InstagramExport.Thread
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(thread.title)
                        .font(Type.body)
                        .foregroundStyle(Label.primary)
                        .lineLimit(1)
                    Text("\(thread.shareCount) shared posts")
                        .font(Type.meta(10))
                        .foregroundStyle(Label.tertiary)
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark").font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Label.primary)
                }
            }
            .padding(Space.base)
            .background(selected ? Surface.elevated : Surface.raised, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                    .stroke(selected ? Surface.hairlineStrong : Surface.hairline, lineWidth: Stroke.thin)
            )
        }
        .buttonStyle(.plain)
    }
}
