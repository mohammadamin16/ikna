import Foundation

/// The proto3 wire subset used by login, deck-list-info and study-cards.
/// Nested scheduling states are kept opaque so newer fields round-trip unchanged.
struct AnkiWire {
    private enum Value {
        case number(UInt64)
        case bytes(Data.SubSequence)
    }

    private var fields: [Int: [Value]] = [:]

    init(_ data: Data) throws {
        var index = data.startIndex
        func varint() throws -> UInt64 {
            var value: UInt64 = 0
            for shift in stride(from: 0, through: 63, by: 7) {
                guard index < data.endIndex else { throw AnkiService.Failure.invalidResponse }
                let byte = data[index]
                index += 1
                guard shift < 63 || byte <= 1 else { throw AnkiService.Failure.invalidResponse }
                value |= UInt64(byte & 0x7f) << shift
                if byte < 0x80 { return value }
            }
            throw AnkiService.Failure.invalidResponse
        }
        func advance(_ size: UInt64) throws -> Range<Data.Index> {
            guard size <= UInt64(data.endIndex - index) else { throw AnkiService.Failure.invalidResponse }
            let start = index
            index += Int(size)
            return start..<index
        }
        while index < data.endIndex {
            let tag = try varint()
            let field = Int(tag >> 3)
            guard (1...0x1fff_ffff).contains(field) else { throw AnkiService.Failure.invalidResponse }
            switch tag & 7 {
            case 0:
                let value = try varint()
                fields[field, default: []].append(.number(value))
            case 1:
                _ = try advance(8) // fixed64
            case 2:
                let size = try varint()
                let range = try advance(size)
                fields[field, default: []].append(.bytes(data[range]))
            case 5:
                _ = try advance(4) // fixed32
            default:
                throw AnkiService.Failure.invalidResponse
            }
        }
    }

    func number(_ field: Int) -> UInt64? {
        for value in (fields[field] ?? []).reversed() {
            if case .number(let number) = value { return number }
        }
        return nil
    }

    func integer(_ field: Int) -> Int64 { Int64(bitPattern: number(field) ?? 0) }

    func count(_ field: Int) throws -> Int {
        guard let count = UInt32(exactly: number(field) ?? 0) else { throw AnkiService.Failure.invalidResponse }
        return Int(count)
    }

    func blobs(_ field: Int) -> [Data] {
        (fields[field] ?? []).compactMap { value in
            if case .bytes(let bytes) = value { return bytes }
            return nil
        }
    }

    func blob(_ field: Int) -> Data? { blobs(field).last }
    func message(_ field: Int) throws -> Self? { try blob(field).map(Self.init) }
    func strings(_ field: Int) throws -> [String] { try blobs(field).map(Self.decodeString) }
    func string(_ field: Int) throws -> String? { try blob(field).map(Self.decodeString) }

    private static func decodeString(_ bytes: Data) throws -> String {
        guard let string = String(data: bytes, encoding: .utf8) else { throw AnkiService.Failure.invalidResponse }
        return string
    }

    struct Writer {
        private(set) var data = Data()

        mutating func integer(_ field: Int, _ value: Int64) {
            guard value != 0 else { return } // proto3 scalar default
            varint(UInt64(field) << 3)
            varint(UInt64(bitPattern: value))
        }

        mutating func bytes(_ field: Int, _ value: Data) {
            varint(UInt64(field) << 3 | 2)
            varint(UInt64(value.count))
            data.append(value)
        }

        private mutating func varint(_ value: UInt64) {
            var remaining = value
            while remaining >= 0x80 {
                data.append(UInt8(truncatingIfNeeded: remaining) | 0x80)
                remaining >>= 7
            }
            data.append(UInt8(remaining))
        }
    }
}
