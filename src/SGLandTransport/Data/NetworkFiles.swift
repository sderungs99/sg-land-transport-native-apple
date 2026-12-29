import Foundation

/// The reference data ships inside the app and is later replaced by a downloaded copy.
nonisolated struct NetworkFiles: Sendable {
    var bundled = Bundle.main.url(forResource: "Network", withExtension: "sqlite")!
    var downloaded = URL.applicationSupportDirectory.appending(path: "Network.sqlite")

    /// The downloaded copy, unless it is missing, damaged, from another table version or older than the one in the app.
    func newest() -> NetworkDatabase {
        let original = try! NetworkDatabase(url: bundled)
        guard let copy = try? NetworkDatabase(url: downloaded),
              copy.version == original.version, copy.downloadedAt > original.downloadedAt
        else { return original }
        return copy
    }

    /// Builds the new copy next to the old one and swaps them only when it is complete.
    @concurrent
    func download(with client: DataMallClient, at date: Date) async throws -> NetworkDatabase {
        let stops = try await client.all(client.stops)
        let services = try await client.all(client.services)
        let calls = try await client.all(client.routeCalls)
        guard !stops.isEmpty, !services.isEmpty, !calls.isEmpty else { throw URLError(.zeroByteResource) }

        let manager = FileManager.default
        try manager.createDirectory(at: downloaded.deletingLastPathComponent(), withIntermediateDirectories: true)
        let partial = downloaded.appendingPathExtension("partial")
        try? manager.removeItem(at: partial)
        try manager.copyItem(at: bundled, to: partial)
        try NetworkDatabase.replaceRows(in: partial, stops: stops, services: services, calls: calls, downloadedAt: date)
        _ = try manager.replaceItemAt(downloaded, withItemAt: partial)
        return try NetworkDatabase(url: downloaded)
    }
}
