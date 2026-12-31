import Foundation
import libzstd

/// Unpacks Zstandard data, which Anki uses for its collection since 2022.
/// iOS has no decoder of its own.
final class ZstandardUnpacker {
    struct Failure: Error {}

    private let stream: OpaquePointer
    private var isAtEndOfFrame = false

    init() throws {
        guard let stream = ZSTD_createDStream() else { throw Failure() }
        self.stream = stream
    }

    deinit { ZSTD_freeDStream(stream) }

    func unpack(_ packed: Data, piece: (Data) throws -> Void) throws {
        var output = [UInt8](repeating: 0, count: ZSTD_DStreamOutSize())
        try packed.withUnsafeBytes { bytes in
            var input = ZSTD_inBuffer(src: bytes.baseAddress, size: bytes.count, pos: 0)
            var isOutputFull = false
            // A full output buffer means that more may wait inside the decoder.
            while input.pos < input.size || isOutputFull {
                let capacity = output.count
                let (result, written) = output.withUnsafeMutableBytes { buffer in
                    var out = ZSTD_outBuffer(dst: buffer.baseAddress, size: buffer.count, pos: 0)
                    let result = ZSTD_decompressStream(stream, &out, &input)
                    return (result, out.pos)
                }
                guard ZSTD_isError(result) == 0 else { throw Failure() }
                isAtEndOfFrame = result == 0
                isOutputFull = written == capacity && !isAtEndOfFrame
                if written > 0 { try piece(Data(output[..<written])) }
            }
        }
    }

    /// Throws when the data stopped in the middle.
    func finish() throws {
        guard isAtEndOfFrame else { throw Failure() }
    }
}
