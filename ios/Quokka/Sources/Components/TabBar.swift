import SwiftUI
import QuokkaDesign

/// Where the app's navigation lives: a capsule of black glass floating on the page.
///
/// Black because the mark is black -- the bar is the one piece of the brand you see on every
/// screen -- and glass so the grid and the sky show through it, smoked, as they run underneath
/// to the bottom edge. The open tab sits on a white highlight that slides to the next one; the
/// others sit back.
struct TabBar: View {
    enum Tab: String, CaseIterable {
        case home, library, studio

        var title: String {
            switch self {
            case .home: "Home"
            case .library: "Library"
            case .studio: "Studio"
            }
        }

        var icon: String {
            switch self {
            case .home: "house.fill"
            case .library: "square.grid.2x2.fill"
            case .studio: "pencil.and.scribble"
            }
        }
    }

    let selection: Tab
    /// Asked rather than assigned, so the root can run the sky's transition on the way.
    var onSelect: (Tab) -> Void = { _ in }
    /// Tapping the open tab again scrolls it back to the top.
    var onReselect: (Tab) -> Void = { _ in }

    @Namespace private var highlight

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases, id: \.self) { tab in
                let active = selection == tab
                Button {
                    Haptics.shared.tick()
                    if active { onReselect(tab) } else { onSelect(tab) }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 18, weight: .semibold))
                        Text(tab.title)
                            .font(Type.tab)
                    }
                    .foregroundStyle(active ? Label.onInverse : Label.onInverse.opacity(Self.restingStrength))
                    .frame(width: Self.slot.width, height: Self.slot.height)
                    .background {
                        if active {
                            Capsule()
                                .fill(Ink.white.opacity(GlassTint.highlight))
                                .matchedGeometryEffect(id: "highlight", in: highlight)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(active ? [.isButton, .isSelected] : .isButton)
            }
        }
        // The inset matches on every side, so the highlight's ends run concentric with the bar's.
        .padding(Space.tight)
        .glassEffect(.smoke.interactive(), in: .capsule)
        // Glass in light mode lifts toward white; the dark material is what reads as smoke.
        .environment(\.colorScheme, .dark)
        .animation(Motion.respecting(Motion.arrive), value: selection)
    }

    private static let slot = CGSize(width: 76, height: 54)
    /// White at this strength on the smoked glass, for the tabs that are not open.
    private static let restingStrength = 0.6
}
