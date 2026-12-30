import SwiftUI

extension View {
    /// Puts the animated Singapore skyline behind the title and the top of a list, with the first row at the waterline.
    /// It moves up with the large title, then at half the speed of the list while it fades out, which leaves a plain title bar.
    func cityHeader() -> some View {
        modifier(CityHeaderModifier())
    }
}

private struct CityHeaderModifier: ViewModifier {
    @State private var horizon = Horizon()

    func body(content: Content) -> some View {
        content
            .contentMargins(.top, horizon.margin, for: .scrollContent)
            .scrollContentBackground(.hidden)
            .scrollEdgeEffectStyle(.soft, for: .top) // The automatic one draws a line across the picture while it fades.
            .onScrollGeometryChange(for: Horizon.self, of: Horizon.init) { horizon = $1 }
            .background { CityHeader(horizon: horizon) }
    }
}

/// Where the skyline stands behind a list, in points.
private nonisolated struct Horizon: Equatable {
    private static let fadeDistance: CGFloat = 100

    /// Points per unit of the art, in which the roofs start at 170, the first row at 600 and the water ends at 700.
    private(set) var scale: CGFloat = 0
    /// The bottom of the navigation bar.
    private var inset: CGFloat = 0
    /// How far the list has scrolled under the navigation bar, up to `fadeDistance`. Negative while it is pulled down.
    private var scrolled: CGFloat = 0

    init() {}

    init(_ geometry: ScrollGeometry) {
        scale = min(geometry.containerSize.width / 1005, geometry.containerSize.height / 1700)
        inset = geometry.contentInsets.top
        // The large title, a refresh, a rotation and the first layout all change the inset, and the offset with it. Their sum is 0
        // at the top every time. With the limit, nothing updates once the skyline is gone.
        scrolled = min(geometry.contentOffset.y + inset, Self.fadeDistance)
    }

    /// The space between the navigation bar and the first row.
    var margin: CGFloat { (600 - 170) * scale }

    /// From 0 to 1, where the skyline is gone.
    var fade: CGFloat { max(scrolled, 0) / Self.fadeDistance }

    /// The bottom of the art when it scrolls at a speed relative to the list. Pulled down, it stays with the list.
    func bottom(speed: CGFloat) -> CGFloat {
        inset + (700 - 170) * scale - (scrolled > 0 ? scrolled * speed : scrolled)
    }
}

private struct CityHeader: View {
    let horizon: Horizon

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let background = Color(.systemGroupedBackground)
        ZStack(alignment: .top) {
            background
            CityArtView(playback: playback, scale: horizon.scale)
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [background.opacity(0), background], startPoint: .top, endPoint: .bottom)
                        .frame(height: 114 * horizon.scale) // The water, from the ground line down
                }
                .frame(height: horizon.bottom(speed: reduceMotion ? 1 : 0.5))
            background.opacity(horizon.fade)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private var playback: CityArtView.Playback {
        if reduceMotion {
            .still(at: 12) // The helicopter and its banner are mid-screen.
        } else if horizon.fade < 1 && scenePhase == .active {
            .playing
        } else {
            .paused
        }
    }
}

#Preview {
    NavigationStack {
        List(0..<20) { Text("Row \($0)") }
            .cityHeader()
            .navigationTitle("Nearby Stops")
    }
}
