import Darwin.Mach
import Foundation

extension Mach {
    /// A payload for a MIG message.
    public protocol MIGPayload: Mach.MessagePayload {}

    /// A payload for a MIG message containing an NDR record.
    /// - Important: The NDR record must be the first field in the payload.
    public protocol MIGPayloadWithNDR: Mach.MIGPayload, Mach.TrivialMessagePayload {
        /// The NDR record for the payload.
        var NDR: NDR_record_t { get }
    }

    /// A payload for a MIG message containing an NDR record and an inner payload.
    public struct MIGPayloadPrefixedWithNDR<InnerPayload: BitwiseCopyable>: Mach.MIGPayload {
        public let NDR: NDR_record_t
        public let innerPayload: InnerPayload

        public init(
            NDR: NDR_record_t = NDR_record_t(),
            innerPayload: InnerPayload
        ) {
            self.NDR = NDR
            self.innerPayload = innerPayload
        }

        public static func fromPayloadData(_ data: Data) -> Self? {
            let requiredSize = MemoryLayout<NDR_record_t>.size + MemoryLayout<InnerPayload>.size
            guard data.count >= requiredSize else { return nil }

            return data.withUnsafeBytes { buffer in
                let ndr = buffer.load(fromByteOffset: 0, as: NDR_record_t.self)
                let innerPayload = buffer.load(
                    fromByteOffset: MemoryLayout<NDR_record_t>.size,
                    as: InnerPayload.self
                )
                return Self(NDR: ndr, innerPayload: innerPayload)
            }
        }

        public var payloadData: Data {
            let totalSize = MemoryLayout<NDR_record_t>.size + MemoryLayout<InnerPayload>.size
            var data = Data(repeating: 0, count: totalSize)
            data.withUnsafeMutableBytes { buffer in
                buffer.storeBytes(of: NDR, toByteOffset: 0, as: NDR_record_t.self)
                buffer.storeBytes(
                    of: innerPayload,
                    toByteOffset: MemoryLayout<NDR_record_t>.size,
                    as: InnerPayload.self
                )
            }
            return data
        }
    }

    /// A payload for a MIG message containing only an NDR record.
    public struct MIGPayloadWithOnlyNDR: Mach.MIGPayloadWithNDR {
        public var NDR: NDR_record_t
        public init(NDR: NDR_record_t) {
            self.NDR = NDR
        }
    }
}

extension Mach {
    /// A payload for a simple MIG reply with no output, or an error reply (the layout of `mig_reply_error_t`).
    public struct MIGReturnCodePayload: Mach.MIGPayloadWithNDR {
        public var NDR: NDR_record_t
        public var returnCode: kern_return_t

        public init(NDR: NDR_record_t = .current, returnCode: kern_return_t) {
            self.NDR = NDR
            self.returnCode = returnCode
        }
    }

    /// A payload for a simple MIG reply with output: an NDR record, a return code, and an inner payload (the output).
    /// - Important: MIG packs messages to 4 bytes (`__MigPackStructs`), so the inner payload starts right after the
    /// return code, and must not rely on any larger alignment or padding.
    public struct MIGPayloadWithReturnCode<InnerPayload: BitwiseCopyable>: Mach.MIGPayload {
        public var NDR: NDR_record_t
        public var returnCode: kern_return_t
        public var innerPayload: InnerPayload

        public init(
            NDR: NDR_record_t = .current, returnCode: kern_return_t = KERN_SUCCESS,
            innerPayload: InnerPayload
        ) {
            self.NDR = NDR
            self.returnCode = returnCode
            self.innerPayload = innerPayload
        }

        /// The offset of the return code.
        private static var returnCodeOffset: Int { MemoryLayout<NDR_record_t>.size }

        /// The offset of the inner payload.
        private static var innerPayloadOffset: Int {
            returnCodeOffset + MemoryLayout<kern_return_t>.size
        }

        public static func fromPayloadData(_ data: Data) -> Self? {
            guard data.count == Self.innerPayloadOffset + MemoryLayout<InnerPayload>.size else {
                return nil
            }
            return data.withUnsafeBytes {
                Self(
                    NDR: $0.loadUnaligned(as: NDR_record_t.self),
                    returnCode: $0.loadUnaligned(
                        fromByteOffset: Self.returnCodeOffset, as: kern_return_t.self),
                    innerPayload: $0.loadUnaligned(
                        fromByteOffset: Self.innerPayloadOffset, as: InnerPayload.self)
                )
            }
        }

        public var payloadData: Data {
            var data = Data(count: Self.innerPayloadOffset + MemoryLayout<InnerPayload>.size)
            data.withUnsafeMutableBytes {
                $0.storeBytes(of: self.NDR, as: NDR_record_t.self)
                $0.storeBytes(
                    of: self.returnCode, toByteOffset: Self.returnCodeOffset, as: kern_return_t.self
                )
                $0.storeBytes(
                    of: self.innerPayload, toByteOffset: Self.innerPayloadOffset,
                    as: InnerPayload.self)
            }
            return data
        }
    }
}

extension NDR_record_t {
    /// The NDR record for the current machine, as in `NDR_record` (which Swift can't reference safely, as it's a
    /// mutable global).
    /// - Note: This matches XNU's `ndr_def.h` for both arm64 and x86_64.
    public static let current = NDR_record_t(
        mig_vers: 0, if_vers: 0, reserved1: 0,
        mig_encoding: UInt8(NDR_PROTOCOL_2_0),
        int_rep: UInt8(NDR_INT_LITTLE_ENDIAN), char_rep: UInt8(NDR_CHAR_ASCII),
        float_rep: UInt8(NDR_FLOAT_IEEE), reserved2: 0
    )
}

/// Data as a MIG payload.
extension Data: Mach.MIGPayload {}

/// A non-existent MIG payload.
extension Never: Mach.MIGPayload {}
