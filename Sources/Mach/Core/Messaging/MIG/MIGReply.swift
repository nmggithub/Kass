import Darwin.Mach
import Foundation

extension Mach {
    /// A MIG reply message.
    /// - Important: The payload type describes the whole payload, which MIG lays out depending on whether the reply
    /// is complex:
    ///   - A simple reply (without descriptors) always starts with an NDR record and a return code (`RetCode`),
    ///   followed by any output (see ``Mach/MIGPayloadWithReturnCode`` and ``Mach/MIGReturnCodePayload``).
    ///   - A complex reply (with descriptors) has no return code, as success is implied. It starts with an NDR record
    ///   only if there is output data (see ``Mach/MIGPayloadPrefixedWithNDR``), and is otherwise empty (`Never`).
    open class MIGReply<MIGPayloadType: Mach.MIGPayload>: Mach.Message,
        Mach.MessageWithTypedPayload
    {
        public typealias PayloadType = MIGPayloadType

        /// The return code of the routine.
        /// - Note: Like MIG-generated code, this reads the return code after the NDR record in a simple reply. Complex
        /// replies don't carry a return code, so this is `KERN_SUCCESS` for them. For a simple reply that is too short
        /// to contain a return code, this is `nil`.
        public var returnCode: kern_return_t? {
            guard !self.header.bits.isMessageComplex else { return KERN_SUCCESS }
            let offset =
                MemoryLayout<mig_reply_error_t>.offset(of: \.RetCode)!
                - MemoryLayout<mach_msg_header_t>.size
            guard let payload = self.payload,
                payload.count >= offset + MemoryLayout<kern_return_t>.size
            else { return nil }
            return payload.withUnsafeBytes {
                $0.loadUnaligned(fromByteOffset: offset, as: kern_return_t.self)
            }
        }
    }
}
