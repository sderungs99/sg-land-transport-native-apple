import SwiftUI

/// The entries of the Flutter app's drawer.
struct AboutMenu: ToolbarContent {
    @State private var isShowingAbout = false

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu("More", systemImage: "ellipsis") {
                ShareLink(
                    item: "Check out SG Land Transport here: https://sglandtransport.app", subject: Text("SG Land Transport")
                )
                Button("About SG Land Transport", systemImage: "info.circle") { isShowingAbout = true }
            }
            .sheet(isPresented: $isShowingAbout) { AboutScreen() }
        }
    }
}
