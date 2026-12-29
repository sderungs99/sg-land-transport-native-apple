import SwiftUI

/// The skyline as the first thing in a list. It scrolls away with the content.
struct CityHeaderSection: View {
    @Environment(\.verticalSizeClass) private var height

    var body: some View {
        Section {
            CityHeader()
                .aspectRatio(402 / 280, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 26, style: .continuous))
                .frame(maxHeight: height == .compact ? 160 : 320)
                .frame(maxWidth: .infinity)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        }
    }
}

extension View {
    /// For a loading, empty or error message that takes the place of a list's rows.
    func asListMessage() -> some View {
        frame(maxWidth: .infinity, minHeight: 240)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}
