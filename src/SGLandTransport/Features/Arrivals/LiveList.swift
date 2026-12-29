import SwiftUI

/// A list of live data with its loading, empty and error states.
struct LiveList<Value: Collection, Rows: View, Empty: View>: View {
    let data: LiveData<Value>
    let refresh: () async -> Void
    @ViewBuilder let rows: (Value) -> Rows
    @ViewBuilder let empty: Empty

    var body: some View {
        if let value = data.value {
            List {
                if let failure = data.failure, let loadedAt = data.loadedAt {
                    StaleNotice(failure: failure, loadedAt: loadedAt, retry: refresh)
                }
                if value.isEmpty {
                    empty
                } else {
                    rows(value)
                }
            }
            .refreshable { await refresh() }
        } else if let failure = data.failure {
            ContentUnavailableView {
                Label("Can't Load Arrivals", systemImage: "wifi.exclamationmark")
            } description: {
                Text(failure)
            } actions: {
                RetryButton(retry: refresh)
            }
        } else {
            ProgressView()
        }
    }
}

private struct StaleNotice: View {
    let failure: String
    let loadedAt: Date
    let retry: () async -> Void

    var body: some View {
        Section {
            Label {
                Text(failure)
                Text("Showing times from \(loadedAt, format: .dateTime.hour().minute())").font(.footnote)
            } icon: {
                Image(systemName: "wifi.exclamationmark")
            }
            RetryButton(retry: retry)
        }
    }
}

private struct RetryButton: View {
    let retry: () async -> Void

    var body: some View {
        Button("Retry") { Task { await retry() } }
    }
}
