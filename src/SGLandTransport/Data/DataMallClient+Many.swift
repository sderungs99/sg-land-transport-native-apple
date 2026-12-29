import Foundation

nonisolated extension DataMallClient {
    /// DataMall answers bursts of more than about 6 requests with an error, so stay below that.
    private static var width: Int { 4 }

    /// Pages until DataMall returns an empty page.
    func all<Row: Sendable>(_ page: @escaping @Sendable (_ skip: Int) async throws -> [Row]) async throws -> [Row] {
        var rows: [Row] = []
        for start in stride(from: 0, to: Int.max, by: Self.width * Self.pageSize) {
            let skips = (0..<Self.width).map { start + $0 * Self.pageSize }
            let pages = try await concurrently(skips) { skip in try await retrying { try await page(skip) } }
            for skip in skips {
                guard let page = pages[skip], !page.isEmpty else { return rows }
                rows += page
            }
        }
        return rows
    }

    /// The live arrivals at several stops, by stop code.
    func arrivals(atStops codes: [String]) async throws -> [String: [ArrivalResponseRow]] {
        try await concurrently(codes) { try await arrivals(atStop: $0) }
    }

    /// Runs one request per key, a few at a time.
    private func concurrently<Key: Hashable & Sendable, Value: Sendable>(
        _ keys: [Key], _ request: @escaping @Sendable (Key) async throws -> Value
    ) async throws -> [Key: Value] {
        try await withThrowingTaskGroup(of: (Key, Value).self) { group in
            var waiting = keys.dropFirst(Self.width).makeIterator()
            for key in keys.prefix(Self.width) { group.addTask { (key, try await request(key)) } }
            var values: [Key: Value] = [:]
            while let (key, value) = try await group.next() {
                values[key] = value
                if let key = waiting.next() { group.addTask { (key, try await request(key)) } }
            }
            return values
        }
    }

    private func retrying<Value>(_ request: () async throws -> Value) async throws -> Value {
        for delay in [1, 2, 4] {
            do {
                return try await request()
            } catch let error as DataMallError where error.isTemporary {
                try await Task.sleep(for: .seconds(delay))
            }
        }
        return try await request()
    }
}
