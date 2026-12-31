import Foundation

/// Reads single files out of a zip archive. Only what Anki packages need.
/// The archive is memory-mapped, because a collection with sounds and images can be very large.
struct ZipArchive {
    enum Failure: Error {
        case notAZip
        case unsupported
    }

    private struct Entry {
        let method: UInt64
        let compressedSize: Int
        let headerOffset: Int
    }

    private let data: Data
    private var entries: [String: Entry] = [:]

    init(url: URL) throws {
        try self.init(data: Data(contentsOf: url, options: .mappedIfSafe))
    }

    init(data: Data) throws {
        self.data = data
        guard let end = Self.endOfCentralDirectory(in: data) else { throw Failure.notAZip }
        var offset = try number(at: end + 16, bytes: 4)
        if offset == 0xFFFF_FFFF {
            // Over 4 GB: the real offset is in the zip64 record, found through its locator.
            guard try number(at: end - 20, bytes: 4) == 0x0706_4B50 else { throw Failure.notAZip }
            let record = try Int(clamping: number(at: end - 12, bytes: 8))
            offset = try number(at: record + 48, bytes: 8)
        }
        var position = Int(clamping: offset)
        while try number(at: position, bytes: 4) == 0x0201_4B50 {
            let nameLength = try Int(number(at: position + 28, bytes: 2))
            let extraLength = try Int(number(at: position + 30, bytes: 2))
            let commentLength = try Int(number(at: position + 32, bytes: 2))
            let extraStart = position + 46 + nameLength
            var compressedSize = try number(at: position + 20, bytes: 4)
            var headerOffset = try number(at: position + 42, bytes: 4)

            // The zip64 field holds, in this order, only the values that didn't fit.
            var extra = extraStart
            while extra + 4 <= extraStart + extraLength {
                let length = try Int(number(at: extra + 2, bytes: 2))
                if try number(at: extra, bytes: 2) == 1 {
                    var value = extra + 4
                    if try number(at: position + 24, bytes: 4) == 0xFFFF_FFFF { value += 8 }
                    if compressedSize == 0xFFFF_FFFF {
                        compressedSize = try number(at: value, bytes: 8)
                        value += 8
                    }
                    if headerOffset == 0xFFFF_FFFF { headerOffset = try number(at: value, bytes: 8) }
                }
                extra += 4 + length
            }

            let name = String(decoding: try slice(from: position + 46, count: nameLength), as: UTF8.self)
            entries[name] = Entry(
                method: try number(at: position + 10, bytes: 2),
                compressedSize: Int(clamping: compressedSize),
                headerOffset: Int(clamping: headerOffset)
            )
            position = extraStart + extraLength + commentLength
        }
    }

    func contains(_ name: String) -> Bool { entries[name] != nil }

    /// The unpacked file, handed over in pieces.
    func read(_ name: String, piece: (Data) throws -> Void) throws {
        guard let entry = entries[name] else { throw Failure.notAZip }
        let header = entry.headerOffset
        guard try number(at: header, bytes: 4) == 0x0403_4B50 else { throw Failure.notAZip }
        let start = try header + 30 + Int(number(at: header + 26, bytes: 2)) + Int(number(at: header + 28, bytes: 2))
        let packed = try slice(from: start, count: entry.compressedSize)
        switch entry.method {
        case 0: try Self.forEachPiece(of: packed, piece)
        case 8: try Inflate.unpack(packed, piece: piece)
        default: throw Failure.unsupported
        }
    }

    static func forEachPiece(of data: Data, size: Int = 1 << 18, _ body: (Data) throws -> Void) rethrows {
        var position = data.startIndex
        while position < data.endIndex {
            let next = min(position + size, data.endIndex)
            try body(data[position..<next])
            position = next
        }
    }

    // MARK: Bytes

    private func slice(from start: Int, count: Int) throws -> Data {
        guard start >= 0, count >= 0, start <= data.count, count <= data.count - start else { throw Failure.notAZip }
        return data[(data.startIndex + start)..<(data.startIndex + start + count)]
    }

    /// A little-endian number.
    private func number(at offset: Int, bytes: Int) throws -> UInt64 {
        try slice(from: offset, count: bytes).reversed().reduce(0) { $0 << 8 | UInt64($1) }
    }

    /// The record at the end of every zip. A comment of up to 64 KB can follow it.
    private static func endOfCentralDirectory(in data: Data) -> Int? {
        guard data.count >= 22 else { return nil }
        let signature = Data([0x50, 0x4B, 0x05, 0x06])
        let searched = data.suffix(22 + 0xFFFF)
        return searched.range(of: signature, options: .backwards).map { $0.lowerBound - data.startIndex }
    }
}
