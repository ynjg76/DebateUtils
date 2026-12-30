import Foundation
import SQLite3

public struct DatabaseError: Error, Equatable {
    public let message: String
    /// The file itself is damaged, so repeating the request cannot help.
    let isCorruption: Bool

    init(message: String, isCorruption: Bool = false) {
        self.message = message
        self.isCorruption = isCorruption
    }
}

enum DatabaseValue {
    case text(String), integer(Int64), real(Double), blob(Data)
}

/// A small wrapper around SQLite. Used only from inside `EvidenceIndex`.
final class Database: @unchecked Sendable {
    private var handle: OpaquePointer?
    private static let copyBytes = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    init(url: URL) throws {
        var opened: OpaquePointer?
        let result = sqlite3_open(url.path, &opened)
        guard let opened else { throw DatabaseError(message: "Out of memory") }
        guard result == SQLITE_OK else {
            let error = DatabaseError(message: String(cString: sqlite3_errmsg(opened)))
            sqlite3_close(opened)
            throw error
        }
        handle = opened
    }

    deinit { close() }

    /// Must come before deleting the file, or closing later would disturb its replacement.
    func close() {
        sqlite3_close(handle)
        handle = nil
    }

    func execute(_ sql: String) throws {
        guard sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK else { throw lastError }
    }

    func run(_ sql: String, _ values: [DatabaseValue] = []) throws {
        _ = try query(sql, values) { _ in }
    }

    func query<T>(_ sql: String, _ values: [DatabaseValue] = [], row: (Row) throws -> T) throws -> [T] {
        var prepared: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &prepared, nil) == SQLITE_OK, let prepared else {
            throw lastError
        }
        defer { sqlite3_finalize(prepared) }
        for (index, value) in values.enumerated() { bind(value, to: Int32(index + 1), of: prepared) }
        var rows: [T] = []
        while true {
            switch sqlite3_step(prepared) {
            case SQLITE_ROW: rows.append(try row(Row(statement: prepared)))
            case SQLITE_DONE: return rows
            default: throw lastError
            }
        }
    }

    func transaction(_ work: () throws -> Void) throws {
        try execute("BEGIN IMMEDIATE")
        do {
            try work()
            try execute("COMMIT")
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    var lastInsertedRow: Int64 { sqlite3_last_insert_rowid(handle) }

    private var lastError: DatabaseError {
        let code = sqlite3_errcode(handle) & 0xFF
        return DatabaseError(
            message: String(cString: sqlite3_errmsg(handle)),
            isCorruption: code == SQLITE_CORRUPT || code == SQLITE_NOTADB)
    }

    private func bind(_ value: DatabaseValue, to index: Int32, of statement: OpaquePointer) {
        switch value {
        case .text(let text): sqlite3_bind_text(statement, index, text, -1, Self.copyBytes)
        case .integer(let number): sqlite3_bind_int64(statement, index, number)
        case .real(let number): sqlite3_bind_double(statement, index, number)
        case .blob(let data):
            _ = data.withUnsafeBytes {
                sqlite3_bind_blob(statement, index, $0.baseAddress, Int32($0.count), Self.copyBytes)
            }
        }
    }

    struct Row {
        fileprivate let statement: OpaquePointer

        func text(_ column: Int32) -> String {
            sqlite3_column_text(statement, column).map { String(cString: $0) } ?? ""
        }
        func integer(_ column: Int32) -> Int64 { sqlite3_column_int64(statement, column) }
        func real(_ column: Int32) -> Double { sqlite3_column_double(statement, column) }
        func blob(_ column: Int32) -> Data {
            guard let bytes = sqlite3_column_blob(statement, column) else { return Data() }
            return Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, column)))
        }
    }
}
