import Compression
import Foundation

/// Unpacks raw deflate data, the usual compression inside a zip.
enum Inflate {
    static func unpack(_ packed: Data, piece: (Data) throws -> Void) throws {
        var remaining = packed
        let filter = try InputFilter(.decompress, using: .zlib) { (count: Int) -> Data? in
            let next = remaining.prefix(count)
            remaining = remaining.dropFirst(count)
            return next.isEmpty ? nil : next
        }
        while let unpacked = try filter.readData(ofLength: 1 << 18), !unpacked.isEmpty {
            try piece(unpacked)
        }
    }
}
