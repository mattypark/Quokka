import SwiftUI
import UIKit
import QuokkaDesign

struct RootView: View {
    @Environment(AppState.self) private var state
    @State private var tab: TabBar.Tab = Self.launchTab
    @State private var needsOnboarding = !Self.skipsOnboarding && !UserDefaults.standard.bool(forKey: "quokkaOnboarded")
    @State private var importing = false

    // One stack per tab, held here so the tab bar can pop one to its root when its tab is
    // tapped again, and so switching tabs never loses where a person was.
    @State private var homePath = NavigationPath()
    @State private var libraryPath = NavigationPath()
    @State private var studioPath = NavigationPath()
    @State private var showingSettings = false
    @State private var scrollToTop: [TabBar.Tab: Int] = [:]
    /// A picture of the screen as it was, laid over a change to or from Home while the liquid
    /// carries it off. Nil when nothing is changing.
    @State private var cover: UIImage?
    /// Where the liquid's edge is, 0 to 1 down the screen.
    @State private var skyLevel: CGFloat = 0
    /// Whether the picture sits below the edge -- Home pouring down over it -- rather than
    /// above it, draining off the top.
    @State private var coverBelow = false
    @State private var pouring = false

    /// Whether onboarding should be skipped for this launch.
    ///
    /// A screenshot run deep-linking to a screen would otherwise be stopped at the first one.
    private static var skipsOnboarding: Bool {
        #if DEBUG
        UserDefaults.standard.string(forKey: "quokkaTab") != nil
            || UserDefaults.standard.string(forKey: "quokkaScreen") != nil
        #else
        false
        #endif
    }

    /// Lets a screenshot run open on a specific tab. Debug-only, so it cannot ship.
    private static var launchTab: TabBar.Tab {
        #if DEBUG
        if let name = UserDefaults.standard.string(forKey: "quokkaTab"),
           let tab = TabBar.Tab(rawValue: name) {
            return tab
        }
        #endif
        return .home
    }

    var body: some View {
        ZStack {
            Surface.canvas.ignoresSafeArea()

            if needsOnboarding {
                OnboardingView {
                    UserDefaults.standard.set(true, forKey: "quokkaOnboarded")
                    withAnimation(Motion.respecting(.easeOut(duration: 0.35))) { needsOnboarding = false }
                }
                .transition(.opacity)
            } else {
                content
                    .transition(.opacity)
            }
        }
        // Light everywhere -- the interface is paper -- except the all-sky first screen, where
        // the status bar needs white text to read.
        .preferredColorScheme(needsOnboarding ? .dark : .light)
        .task {
            state.drainInbox()
            state.importFixtureIfRequested()
            state.seedIdeasIfRequested()
            state.seedSampleTranscriptsIfRequested()
            await state.addLinksIfRequested()
            state.transcribeIfRequested()
            await demoTransitionIfRequested()
            await demoPassageIfRequested()
            await openImportIfRequested()
        }
    }

    /// The bar steps aside on a pushed screen. An item page ends in its own Save pill and a
    /// playlist in its own action pill -- Cosmos shows one floating control at a time.
    private var showsTabBar: Bool {
        switch tab {
        case .home: homePath.isEmpty
        case .library: libraryPath.isEmpty
        case .studio: studioPath.isEmpty
        }
    }

    private var content: some View {
        ZStack(alignment: .bottom) {
            // All three stay alive, so a tab comes back exactly as it was left -- scroll
            // position, pushed screen and all.
            ZStack {
                page(.library) {
                    LibraryView(path: $libraryPath, scrollToTop: scrollToTop[.library, default: 0]) {
                        importing = true
                    }
                }
                page(.studio) {
                    StudioView(path: $studioPath, scrollToTop: scrollToTop[.studio, default: 0])
                }
                page(.home) {
                    HomeView(
                        path: $homePath,
                        scrollToTop: scrollToTop[.home, default: 0],
                        onImport: { importing = true },
                        onSettings: { showingSettings = true },
                        onLibrary: { select(.library) })
                    .environment(\.skyPassage, SkyPassage(open: openFromHome, back: backToHome))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if showsTabBar {
                TabBar(selection: tab, onSelect: select, onReselect: reselect)
                    .padding(.bottom, Space.snug)
                    .transition(.opacity.combined(with: .offset(y: 12)))
            }

            if let cover {
                Image(uiImage: cover)
                    .resizable()
                    .ignoresSafeArea()
                    .mask(LiquidLevel(level: skyLevel, fillsBelow: coverBelow).ignoresSafeArea())
                    .accessibilityHidden(true)
            }
        }
        .animation(Motion.respecting(.easeOut(duration: 0.2)), value: showsTabBar)
        .sheet(isPresented: $importing) { ImportView() }
        .sheet(isPresented: $showingSettings) { SettingsView() }
    }

    private func page(_ which: TabBar.Tab, @ViewBuilder _ view: () -> some View) -> some View {
        view()
            .opacity(tab == which ? 1 : 0)
            .allowsHitTesting(tab == which)
            .accessibilityHidden(tab != which)
    }

    /// Changes tab, draining or pouring Home when it is one end of the change.
    ///
    /// Leaving Home, the whole of it -- sky, words and all -- drains upward off the page
    /// underneath. Arriving, Home pours down over the page with its words already in it. There
    /// is no fade at either end: a fade shows the paper through the sky and reads as a flash of
    /// white. Between Library and Studio there is no sky, so it is a short crossfade. Under
    /// Reduce Motion every change is a plain cut.
    private func select(_ next: TabBar.Tab) {
        guard next != tab, !pouring else { return }
        guard !Motion.reduced else {
            tab = next
            return
        }
        if tab == .home || next == .home {
            changeUnderCover(pouringHome: next == .home, duration: 0.78) { tab = next }
        } else {
            withAnimation(.easeOut(duration: 0.2)) { tab = next }
        }
    }

    /// Makes a change beneath a picture of the screen as it was, then lets the liquid carry
    /// the picture away.
    ///
    /// Draining, the picture is Home and sits above the edge, which rises off the top.
    /// Pouring, Home is live beneath and the picture of the old page sits below the edge, which
    /// falls to the bottom -- so what pours in is the real Home, at the scroll position it was
    /// left at. The picture swallows touches while it is up, so nothing can be pushed that the
    /// change would then pop.
    private func changeUnderCover(pouringHome: Bool, duration: Double, _ change: @escaping () -> Void) {
        guard let picture = Self.pictureOfScreen() else {
            change()
            return
        }
        cover = picture
        coverBelow = pouringHome
        skyLevel = pouringHome ? 0 : 1
        pouring = true
        Task { @MainActor in
            // One frame for the picture to be on screen before anything changes under it.
            try? await Task.sleep(for: .milliseconds(16))
            withTransaction(\.disablesAnimations, true) { change() }
            // Two more for the new screen to lay out and read its rows, so the liquid uncovers
            // a finished screen rather than one filling in.
            try? await Task.sleep(for: .milliseconds(32))
            await animate(Self.liquid(duration: duration)) { skyLevel = pouringHome ? 1 : 0 }
            cover = nil
            pouring = false
        }
    }

    /// The key window as it looks right now.
    private static func pictureOfScreen() -> UIImage? {
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
        guard let window else { return nil }
        return UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        }
    }

    /// The sky's curve: slow to gather, then quick, then settling -- liquid rather than a
    /// sliding curtain.
    private static func liquid(duration: Double) -> Animation {
        .timingCurve(0.6, 0.02, 0.3, 1, duration: duration)
    }

    /// Opening a page is quicker than changing tab: it is something you asked to see.
    private static let passage = 0.62

    /// Opens a page from Home, draining Home into it.
    ///
    /// The page is pushed beneath a picture of Home with no slide of its own, and Home drains
    /// upward off it. Deeper in the stack it is an ordinary push; under Reduce Motion, a cut.
    private func openFromHome(_ route: Route) {
        guard !pouring else { return }
        guard homePath.isEmpty else {
            homePath.append(route)
            return
        }
        guard !Motion.reduced else {
            withTransaction(\.disablesAnimations, true) { homePath.append(route) }
            return
        }
        changeUnderCover(pouringHome: false, duration: Self.passage) { homePath.append(route) }
    }

    /// Goes back one page on Home's stack, pouring Home over it when that lands on Home.
    ///
    /// The tab change's return, over a page instead of a tab. The edge swipe stays the
    /// system's, because a gesture has to follow the finger.
    private func backToHome() {
        guard !pouring, !homePath.isEmpty else { return }
        guard homePath.count == 1 else {
            homePath.removeLast()
            return
        }
        guard !Motion.reduced else {
            withTransaction(\.disablesAnimations, true) { homePath.removeLast() }
            return
        }
        changeUnderCover(pouringHome: true, duration: Self.passage) { homePath.removeLast() }
    }

    /// Runs an animation and returns once it has finished.
    private func animate(_ animation: Animation, _ change: () -> Void) async {
        await withCheckedContinuation { finished in
            withAnimation(animation, change) { finished.resume() }
        }
    }

    /// Drains to the Library and pours back to Home on its own, so the transition can be
    /// recorded without a hand on the simulator. DEBUG-only; `-quokkaDemoTransition YES`.
    private func demoTransitionIfRequested() async {
        #if DEBUG
        guard UserDefaults.standard.bool(forKey: "quokkaDemoTransition") else { return }
        try? await Task.sleep(for: .seconds(3))
        select(.library)
        try? await Task.sleep(for: .seconds(2.5))
        select(.home)
        #endif
    }

    /// Opens a video from Home and comes back on its own, so the sky draining into a page can be
    /// recorded without a hand on the simulator. DEBUG-only; `-quokkaDemoPush YES`.
    private func demoPassageIfRequested() async {
        #if DEBUG
        guard UserDefaults.standard.bool(forKey: "quokkaDemoPush") else { return }
        try? await Task.sleep(for: .seconds(3))
        let target = state.transcribedItems(limit: 1).first ?? state.items.first
        guard let id = target?.id else { return }
        openFromHome(.item(id))
        try? await Task.sleep(for: .seconds(3))
        backToHome()
        #endif
    }

    /// Opens the import sheet for screenshot runs. DEBUG-only; `-quokkaSheet import`.
    private func openImportIfRequested() async {
        #if DEBUG
        guard UserDefaults.standard.string(forKey: "quokkaSheet") == "import" else { return }
        try? await Task.sleep(for: .milliseconds(600))
        importing = true
        #endif
    }

    /// A second tap on the open tab goes back to its root, and a tap at the root scrolls to
    /// the top.
    private func reselect(_ which: TabBar.Tab) {
        switch which {
        case .home where !homePath.isEmpty: homePath = NavigationPath()
        case .library where !libraryPath.isEmpty: libraryPath = NavigationPath()
        case .studio where !studioPath.isEmpty: studioPath = NavigationPath()
        default: scrollToTop[which, default: 0] += 1
        }
    }
}
