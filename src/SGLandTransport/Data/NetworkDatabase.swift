import Foundation
import SQLite3

/// Read access to the stops, services and routes in one SQLite file. The tables are defined in tools/build_snapshot.py.
nonisolated final class NetworkDatabase: Sendable {
    /// SQLite serialises access to a connection opened with FULLMUTEX.
    nonisolated(unsafe) private let connection: OpaquePointer
    let downloadedAt: Date
    let version: Int

    init(url: URL) throws {
        // SQLite stops reading a file that is replaced while open, which is what a refresh does. A copy in memory (1.5 MB) avoids that.
        let file = try Data(contentsOf: url)
        connection = try Self.open(":memory:", flags: SQLITE_OPEN_READWRITE)
        do {
            try Self.load(file, into: connection)
            version = try Self.rows(connection, "PRAGMA user_version") { $0.int(0) }.first ?? 0
            guard let seconds = try Self.rows(connection, "SELECT downloadedAt FROM source", read: { $0.double(0) }).first else {
                throw DatabaseError(message: "No download date")
            }
            downloadedAt = Date(timeIntervalSince1970: seconds)
        } catch {
            sqlite3_close_v2(connection)
            throw error
        }
    }

    deinit { sqlite3_close_v2(connection) }

    struct DatabaseError: Error { let message: String }

    // MARK: Stops

    func stop(_ code: String) -> BusStop? {
        rows("SELECT \(Self.stopColumns) FROM stop WHERE code = ?", code) { $0.stop }.first
    }

    func stops(within radius: Double = NearbyStop.radius, of position: Coordinate) -> [NearbyStop] {
        // A degree of latitude is 111 km. Singapore is close enough to the equator for the same margin in longitude.
        let margin = radius / 111_000 * 1.01
        let box = rows(
            "SELECT \(Self.stopColumns) FROM stop WHERE latitude BETWEEN ? AND ? AND longitude BETWEEN ? AND ?",
            position.latitude - margin, position.latitude + margin, position.longitude - margin, position.longitude + margin
        ) { $0.stop }
        return NearbyStop.within(radius, of: position, in: box)
    }

    /// Stops whose name, code or road contains the text, ignoring ASCII case.
    func stops(matching text: String) -> [BusStop] {
        guard !text.isEmpty else { return [] }
        return rows("""
            SELECT \(Self.stopColumns) FROM stop
            WHERE instr(lower(name), lower(?1)) OR instr(code, ?1) OR instr(lower(road), lower(?1)) ORDER BY code
            """, text) { $0.stop }
    }

    // MARK: Services

    func services(atStop code: String) -> Set<String> {
        Set(rows("SELECT DISTINCT service FROM call WHERE stop = ?", code) { $0.text(0) })
    }

    /// The trip that a bus with this heading is making from the stop onwards.
    func trip(of service: String, from stopCode: String, heading: ServiceArrivals.Heading) -> Trip? {
        // Each time the service calls at the stop, with the last time it calls at the heading, if it does. Some loops pass their terminal halfway.
        let calls = rows("""
            SELECT direction, sequence,
              (SELECT max(sequence) FROM call AS later
               WHERE later.service = call.service AND later.direction = call.direction
                 AND later.stop = ?3 AND later.sequence > call.sequence)
            FROM call WHERE service = ?1 AND stop = ?2 ORDER BY direction, sequence
            """, service, stopCode, heading.stopCode
        ) { (direction: $0.int(0), sequence: $0.int(1), end: $0.optionalInt(2)) }
        let onward = calls.filter { $0.end != nil }
        let candidates = onward.isEmpty ? calls : onward
        guard let call = candidates.dropFirst(heading.visit - 1).first ?? candidates.first else { return nil }

        let stops = rows("""
            SELECT \(Self.stopColumns) FROM call JOIN stop ON stop.code = call.stop
            WHERE service = ? AND direction = ? AND sequence BETWEEN ? AND ? ORDER BY sequence
            """, service, call.direction, call.sequence, call.end ?? Int.max) { $0.stop }
        let details = rows("SELECT * FROM service WHERE number = ? AND direction = ?", service, call.direction) { $0.service }.first
        let previous = rows("SELECT count(*) FROM call WHERE service = ? AND direction = ? AND sequence < ?", service, call.direction, call.sequence) {
            $0.int(0)
        }.first ?? 0
        return Trip(service: details, previousStops: previous, stops: stops)
    }

    func counts() -> (stops: Int, services: Int, calls: Int) {
        func count(_ table: String) -> Int { rows("SELECT count(*) FROM \(table)") { $0.int(0) }.first ?? 0 }
        return (count("stop"), count("service"), count("call"))
    }

    // MARK: Writing

    /// Fills a copy of a database with new rows. The caller moves the finished file into place.
    static func replaceRows(in url: URL, stops: [BusStop], services: [BusService], calls: [RouteCall], downloadedAt: Date) throws {
        let connection = try open(url.path(percentEncoded: false), flags: SQLITE_OPEN_READWRITE)
        defer { sqlite3_close_v2(connection) }
        try rows(connection, "BEGIN") { _ in }
        for table in ["stop", "service", "call", "source"] { try rows(connection, "DELETE FROM \(table)") { _ in } }
        for stop in stops {
            try rows(connection, "INSERT INTO stop VALUES (?,?,?,?,?)", stop.code, stop.road, stop.name, stop.latitude, stop.longitude) { _ in }
        }
        for service in services {
            let frequency = service.frequency
            try rows(
                connection, "INSERT INTO service VALUES (?,?,?,?,?,?,?,?,?,?)",
                service.number, service.direction, service.operatorCode, service.category, service.originCode, service.destinationCode,
                frequency.morningPeak, frequency.daytime, frequency.eveningPeak, frequency.night
            ) { _ in }
        }
        for call in calls {
            try rows(connection, "INSERT INTO call VALUES (?,?,?,?)", call.service, call.direction, call.sequence, call.stopCode) { _ in }
        }
        try rows(connection, "INSERT INTO source VALUES (?)", downloadedAt.timeIntervalSince1970) { _ in }
        try rows(connection, "COMMIT") { _ in }
    }

    // MARK: SQLite

    private static let stopColumns = "stop.code, stop.road, stop.name, stop.latitude, stop.longitude"

    private static func open(_ path: String, flags: Int32) throws -> OpaquePointer {
        var connection: OpaquePointer?
        let result = sqlite3_open_v2(path, &connection, flags | SQLITE_OPEN_FULLMUTEX, nil)
        guard result == SQLITE_OK, let connection else {
            sqlite3_close_v2(connection)
            throw DatabaseError(message: String(cString: sqlite3_errstr(result)))
        }
        return connection
    }

    private static func load(_ file: Data, into connection: OpaquePointer) throws {
        let size = sqlite3_int64(file.count)
        guard !file.isEmpty, let bytes = sqlite3_malloc64(sqlite3_uint64(size)) else { throw DatabaseError(message: "Empty file") }
        file.copyBytes(to: UnsafeMutableRawBufferPointer(start: bytes, count: file.count))
        // SQLite frees the bytes, also when this fails.
        let result = sqlite3_deserialize(
            connection, "main", bytes.assumingMemoryBound(to: UInt8.self), size, size,
            UInt32(SQLITE_DESERIALIZE_READONLY | SQLITE_DESERIALIZE_FREEONCLOSE)
        )
        guard result == SQLITE_OK else { throw DatabaseError(message: String(cString: sqlite3_errstr(result))) }
    }

    /// For reading. The file was checked when it was opened, so a failure here is a mistake in the SQL.
    private func rows<Value>(_ sql: String, _ arguments: any Sendable..., read: (Row) -> Value) -> [Value] {
        do {
            return try Self.rows(connection, sql, arguments: arguments, read: read)
        } catch {
            assertionFailure("\(error)")
            return []
        }
    }

    @discardableResult
    private static func rows<Value>(
        _ connection: OpaquePointer, _ sql: String, _ arguments: any Sendable..., read: (Row) -> Value
    ) throws -> [Value] {
        try rows(connection, sql, arguments: arguments, read: read)
    }

    private static func rows<Value>(
        _ connection: OpaquePointer, _ sql: String, arguments: [any Sendable], read: (Row) -> Value
    ) throws -> [Value] {
        func check(_ result: Int32, _ expected: Int32) throws {
            guard result == expected else { throw DatabaseError(message: String(cString: sqlite3_errmsg(connection))) }
        }
        var statement: OpaquePointer?
        try check(sqlite3_prepare_v2(connection, sql, -1, &statement, nil), SQLITE_OK)
        defer { sqlite3_finalize(statement) }
        for (index, argument) in zip(Int32(1)..., arguments) {
            switch argument {
            case let text as String:
                let copy = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
                try check(sqlite3_bind_text(statement, index, text, -1, copy), SQLITE_OK)
            case let number as Int: try check(sqlite3_bind_int64(statement, index, Int64(number)), SQLITE_OK)
            case let number as Double: try check(sqlite3_bind_double(statement, index, number), SQLITE_OK)
            default: preconditionFailure("Unsupported SQL argument \(argument)")
            }
        }
        var values: [Value] = []
        while true {
            let result = sqlite3_step(statement)
            guard result == SQLITE_ROW else {
                try check(result, SQLITE_DONE)
                return values
            }
            values.append(read(Row(statement: statement)))
        }
    }

    private struct Row {
        let statement: OpaquePointer?

        func text(_ column: Int32) -> String { sqlite3_column_text(statement, column).map { String(cString: $0) } ?? "" }
        func int(_ column: Int32) -> Int { Int(sqlite3_column_int64(statement, column)) }
        func optionalInt(_ column: Int32) -> Int? { sqlite3_column_type(statement, column) == SQLITE_NULL ? nil : int(column) }
        func double(_ column: Int32) -> Double { sqlite3_column_double(statement, column) }

        var stop: BusStop { BusStop(code: text(0), road: text(1), name: text(2), latitude: double(3), longitude: double(4)) }
        var service: BusService {
            BusService(
                number: text(0), direction: int(1), operatorCode: text(2), category: text(3), originCode: text(4), destinationCode: text(5),
                frequency: .init(morningPeak: text(6), daytime: text(7), eveningPeak: text(8), night: text(9))
            )
        }
    }
}
