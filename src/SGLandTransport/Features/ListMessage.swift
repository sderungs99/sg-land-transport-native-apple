import SwiftUI

extension View {
    /// For a loading, empty or error message that takes the place of a list's rows.
    func asListMessage() -> some View {
        frame(maxWidth: .infinity, minHeight: 240)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}
