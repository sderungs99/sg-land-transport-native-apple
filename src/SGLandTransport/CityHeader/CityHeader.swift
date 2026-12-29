import SwiftUI

/// The animated Singapore skyline. It fills its frame, keeping the top centre of the art visible.
struct CityHeader: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isOnScreen = true

    var body: some View {
        CityArtView(playback: playback)
            .onScrollVisibilityChange(threshold: 0.01) { isOnScreen = $0 }
            .accessibilityHidden(true)
    }

    private var playback: CityArtView.Playback {
        if reduceMotion {
            .still(at: 12) // The helicopter and its banner are mid-screen.
        } else if isOnScreen && scenePhase == .active {
            .playing
        } else {
            .paused
        }
    }
}

#Preview {
    CityHeader()
        .frame(height: 280)
}
