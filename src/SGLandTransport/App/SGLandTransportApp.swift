import SwiftUI

@main
struct SGLandTransportApp: App {
    @State private var app = AppModel.launch()

    var body: some Scene {
        WindowGroup {
            RootView(defaults: app.defaults)
                .environment(app)
                .environment(app.favorites)
                .environment(app.location)
        }
    }
}
