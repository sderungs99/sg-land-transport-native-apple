import StoreKit
import SwiftUI

struct RootView: View {
    enum Section: String {
        case nearby, favorites, search

        static let key = "section"
    }

    @Environment(AppModel.self) private var app
    @Environment(\.requestReview) private var requestReview
    @Environment(\.horizontalSizeClass) private var width
    @State private var section: Section

    init(defaults: UserDefaults) {
        section = defaults.string(forKey: Section.key).flatMap(Section.init) ?? .nearby
    }

    var body: some View {
        TabView(selection: $section) {
            Tab("Nearby Stops", systemImage: "location", value: .nearby) {
                NearbyScreen().environment(\.isTabSelected, section == .nearby).environment(\.horizontalSizeClass, width)
            }
            Tab("Favorite Buses", systemImage: "heart", value: .favorites) {
                FavoritesScreen().environment(\.isTabSelected, section == .favorites).environment(\.horizontalSizeClass, width)
            }
            Tab(value: .search, role: .search) {
                SearchScreen().environment(\.isTabSelected, section == .search).environment(\.horizontalSizeClass, width)
            }
        }
        .tabViewSearchActivation(.searchTabSelection)
        // Keeps the tabs at the bottom on iPad, as on iPhone. With tabs at the top, iOS leaves an empty strip behind them the first time
        // that a tab with two columns is shown (seen on iOS 27.3). The screens get the real width back above.
        .environment(\.horizontalSizeClass, .compact)
        .onChange(of: section) {
            // Search is a detour, as it was in the Flutter app. The next launch opens the section before it.
            if section != .search { app.defaults.set(section.rawValue, forKey: Section.key) }
        }
        .task {
            // The first arrivals go first. Together, both could exceed the rate that DataMall accepts.
            do { try await Task.sleep(for: .seconds(5)) } catch { return }
            await app.refreshNetworkIfOld()
        }
        .task {
            if ReviewPrompt(defaults: app.defaults).shouldAsk(now: app.now()) { requestReview() }
        }
    }
}
