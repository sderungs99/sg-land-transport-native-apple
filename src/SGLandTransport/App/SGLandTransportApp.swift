import SwiftUI

@main
struct SGLandTransportApp: App {
    var body: some Scene {
        WindowGroup { LaunchedApp() }
    }
}

/// Loads the stored data when the first screen appears, not when the process starts. iOS can start the process before the
/// device is first unlocked. Stored values read as missing then, and the favorites would look empty.
private struct LaunchedApp: View {
    private static let app = AppModel.launch()

    var body: some View {
        RootView(defaults: Self.app.defaults)
            .environment(Self.app)
            .environment(Self.app.favorites)
            .environment(Self.app.location)
    }
}
