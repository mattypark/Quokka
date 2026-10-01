import SwiftUI
import QuokkaDesign

/// Adding by link: one post, or a whole board or channel.
///
/// A field, the system Paste button -- which reads the clipboard without the "Allow Paste"
/// prompt, because the tap itself is the permission -- and one Add that fills with liquid from
/// left to right as the link goes in. Pasting a link into the empty field adds it on its own;
/// typing one waits for Add. Under it, what each kind of link does, so pasting a Pinterest board
/// and getting twenty-five pictures is something a person knows they can do rather than
/// something they stumble on.
struct AddLinkSheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    var onImport: () -> Void = {}

    @State private var text = ""
    @State private var working = false
    @State private var result: AppState.AddLinkResult?
    /// How full Add is, 0 to 1.
    @State private var level: CGFloat = 0
    /// The beat with Add full and saying so, before it drains for the next link.
    @State private var landed: String?
    @FocusState private var focused: Bool

    /// Where the pour waits if the save is still going when it gets there: nearly full, so
    /// the last of it going in is the save landing.
    private static let pouredWhileWorking: CGFloat = 0.9
    /// How long Add stays full and says what happened.
    private static let landedPause = Duration.milliseconds(1_100)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.loose) {
                    Text("Add a link")
                        .font(Type.hand(32))
                        .foregroundStyle(Label.primary)

                    VStack(spacing: Space.base) {
                        HStack(spacing: Space.snug) {
                            Image(systemName: "link")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Label.secondary)
                            TextField("Paste a video, a board or a channel", text: $text)
                                .font(Type.field)
                                .keyboardType(.URL)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .focused($focused)
                                .submitLabel(.go)
                                .onSubmit(add)
                                .onChange(of: text) { old, new in
                                    if Self.isPaste(from: old, to: new) { add() }
                                }
                            PasteButton(payloadType: String.self) { strings in
                                guard let first = strings.first else { return }
                                Task { @MainActor in
                                    text = first
                                    add()
                                }
                            }
                            .labelStyle(.iconOnly)
                            .buttonBorderShape(.capsule)
                            .tint(Sky.accent)
                        }
                        .padding(.leading, Space.roomy)
                        .padding(.trailing, Space.snug)
                        .frame(height: Control.fieldHeight + 4)
                        .background(Surface.raised, in: Capsule())
                        .overlay(Capsule().stroke(Surface.hairline, lineWidth: Stroke.thin))

                        Button(action: add) {
                            LiquidPill(title: addTitle, icon: addIcon, level: level)
                        }
                        .buttonStyle(PressStyle())
                        .disabled(working || landed != nil || isEmpty)
                        .opacity(isEmpty && !working && landed == nil ? 0.5 : 1)

                        if let result { outcome(result) }
                    }

                    VStack(alignment: .leading, spacing: Space.base) {
                        SectionLabel(text: "What you can paste")
                        Card(padding: Space.roomy) {
                            VStack(alignment: .leading, spacing: Space.roomy) {
                                kind("play.rectangle.fill", "A video",
                                     "YouTube, TikTok, Instagram, Reddit, Vimeo. Saved with its picture and title, ready to transcribe.")
                                kind("pin.fill", "A Pinterest board or profile",
                                     "Brings in its latest 25 pins, each with its picture.")
                                kind("square.grid.3x3.fill", "An Are.na channel",
                                     "Brings in up to 100 of its pictures.")
                                kind("safari.fill", "Any web page",
                                     "Saved with the preview image the page publishes.")
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: Space.base) {
                        SectionLabel(text: "Or bring everything")
                        Button {
                            dismiss()
                            // One sheet has to finish leaving before another can arrive; asked
                            // for at once, the second is silently dropped.
                            Task {
                                try? await Task.sleep(for: .milliseconds(450))
                                onImport()
                            }
                        } label: {
                            Card(padding: Space.roomy) {
                                HStack(spacing: Space.base) {
                                    Image(systemName: "square.and.arrow.down.fill")
                                        .font(.system(size: 18))
                                        .foregroundStyle(Sky.accent)
                                        .frame(width: 28)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Import your Instagram")
                                            .font(Type.bodyEmphasis)
                                            .foregroundStyle(Label.primary)
                                        Text("Saved, liked and sent-to-yourself, from Instagram’s own export.")
                                            .font(Type.caption)
                                            .foregroundStyle(Label.secondary)
                                            .multilineTextAlignment(.leading)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(Label.dim)
                                }
                            }
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(.horizontal, Space.gutter)
                .padding(.vertical, Space.loose)
            }
            .background(Surface.canvas)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.font(Type.control)
                }
            }
        }
        .tint(Label.primary)
        .presentationDetents([.large])
        .onAppear { focused = true }
        .task { await pasteForScreenshot() }
    }

    /// Lands a link in the field the way a paste does, so a screenshot run can record the pour
    /// through the real path. DEBUG-only; `-quokkaPasteLink <url>`.
    private func pasteForScreenshot() async {
        #if DEBUG
        guard let link = UserDefaults.standard.string(forKey: "quokkaPasteLink") else { return }
        try? await Task.sleep(for: .seconds(1.5))
        text = link
        #endif
    }

    private func kind(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: Space.base) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundStyle(Sky.accent)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Type.bodyEmphasis)
                    .foregroundStyle(Label.primary)
                Text(detail)
                    .font(Type.caption)
                    .foregroundStyle(Label.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func outcome(_ result: AppState.AddLinkResult) -> some View {
        let (icon, message, good): (String, String, Bool) = {
            switch result {
            case .saved: return ("checkmark.circle.fill", "Saved. Its picture and title are on the way.", true)
            case .alreadySaved: return ("checkmark.circle", "Already in your library.", true)
            case .collection(let name, let added, let found):
                let already = found - added
                let tail = already > 0 ? " \(already) were already here." : ""
                return ("checkmark.circle.fill", "Added \(added) from \(name).\(tail)", true)
            case .notALink: return ("exclamationmark.circle", "That isn’t a link Quokka can save.", false)
            case .failed(let reason): return ("exclamationmark.circle", reason, false)
            }
        }()
        HStack(alignment: .top, spacing: Space.snug) {
            Image(systemName: icon)
                .foregroundStyle(good ? Sky.accent : Label.secondary)
            Text(message)
                .font(Type.captionEmphasis)
                .foregroundStyle(Label.primary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(Space.base)
        .background(good ? Sky.tint : Surface.field, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
        .transition(.opacity)
    }

    private var isEmpty: Bool { text.trimmingCharacters(in: .whitespaces).isEmpty }

    private var addTitle: String { landed ?? (working ? "Adding…" : "Add") }

    private var addIcon: String? {
        if landed != nil { return "checkmark" }
        return working ? nil : "plus"
    }

    /// A link landing in an empty field all at once is a paste. Typing arrives a character at a
    /// time, and a keyboard suggestion like ".com" only ever lands on text already there, so
    /// neither sets it off.
    static func isPaste(from old: String, to new: String) -> Bool {
        guard old.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        let pasted = new.trimmingCharacters(in: .whitespacesAndNewlines)
        return pasted.count >= 8 && pasted.contains(".") && !pasted.contains(" ")
    }

    /// Pours Add full while the link goes in, then says what happened and drains it.
    ///
    /// The pour runs its whole course even when the save is instant, so it always reads as
    /// liquid rather than a flash. Under Reduce Motion every level change is a cut.
    private func add() {
        let raw = text
        guard !raw.trimmingCharacters(in: .whitespaces).isEmpty, !working, landed == nil else { return }
        working = true
        focused = false
        withAnimation(Motion.respecting(.easeOut(duration: 0.2))) { result = nil }
        Haptics.shared.tick()
        withAnimation(Motion.respecting(Motion.pour)) { level = Self.pouredWhileWorking }

        Task {
            let started = ContinuousClock.now
            let outcome = await state.addLink(raw)
            if !Motion.reduced {
                let pour = Duration.milliseconds(Int(Motion.pourDuration * 1_000))
                let left = pour - (ContinuousClock.now - started)
                if left > .zero { try? await Task.sleep(for: left) }
            }

            switch outcome {
            case .saved, .collection, .alreadySaved:
                withAnimation(Motion.respecting(Motion.topUp)) { level = 1 }
                if case .alreadySaved = outcome {
                    Haptics.shared.tick()
                    landed = "Already saved"
                } else {
                    Haptics.shared.saved()
                    landed = "Added"
                    text = ""
                }
            case .notALink, .failed:
                Haptics.shared.rejected()
            }
            withAnimation(Motion.respecting(.easeOut(duration: 0.2))) { result = outcome }
            working = false

            if landed != nil { try? await Task.sleep(for: Self.landedPause) }
            withAnimation(Motion.respecting(Motion.drain)) { level = 0 }
            landed = nil
        }
    }
}
