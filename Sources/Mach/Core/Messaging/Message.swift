import Darwin.Mach
import Foundation

/// Message extensions.
extension Mach {
    /// A message.
    open class Message {
        /// The memory alignment of the message.
        internal static var alignment: Int { MemoryLayout<mach_msg_header_t>.alignment }

        /// The message header.
        public var header: mach_msg_header_t

        /// The message body.
        public var body: Mach.MessageBody? {
            didSet {
                self.header.bits.isMessageComplex = self.body != nil
            }
        }

        /// The message payload buffer.
        public var payload: Data?

        /// The message trailer.
        public var trailer: mach_msg_max_trailer_t?

        /// The size of the message body.
        internal var bodySize: Int { body?.totalSize ?? 0 }

        /// The size of the message payload.
        internal var payloadSize: Int { payload?.count ?? 0 }

        /// The size of the message payload as advertised in the header.
        internal var advertisedPayloadSize: Int {
            Int(header.msgh_size) - MemoryLayout<mach_msg_header_t>.size - bodySize
        }

        /// The size of the message buffer.
        internal var bufferSize: Int {
            // The trailer starts after the message is padded to its alignment, which `sendSize` includes.
            Int(self.sendSize) + MemoryLayout<mach_msg_max_trailer_t>.size
        }

        /// Allocates a message buffer, serializes it with the message contents, and returns a header pointer.
        /// - Warning: Deallocation is the responsibility of the caller.
        public func serialize() -> UnsafeMutablePointer<mach_msg_header_t> {
            // Allocate the buffer.
            let startPointer = UnsafeMutableRawPointer.allocate(
                byteCount: self.bufferSize, alignment: Self.alignment
            )

            // Create a mutable pointer to advance through the buffer.
            var serializingPointer = startPointer

            // Zero out the buffer.
            serializingPointer.initializeMemory(
                as: UInt8.self, repeating: 0, count: self.bufferSize
            )

            // Write the header.
            let headerPointer = serializingPointer.bindMemory(
                to: mach_msg_header_t.self, capacity: 1
            )
            headerPointer.pointee =
                self.header  // This is pass-by-value, so we don't have to worry about what happens if `self.header` changes later.
            serializingPointer += MemoryLayout<mach_msg_header_t>.size

            // Write the body, if it exists.
            if let ownBody = self.body {
                let bodyPointer = serializingPointer.bindMemory(
                    to: mach_msg_body_t.self, capacity: 1
                )
                ownBody.withUnsafeSerializedBody {
                    UnsafeMutableRawPointer(bodyPointer).copyMemory(
                        from: $0,
                        byteCount: ownBody.totalSize
                    )
                }
                serializingPointer += ownBody.totalSize
            }

            // Write the payload, if it exists.
            if let ownPayload = self.payload {
                ownPayload.copyBytes(
                    to: UnsafeMutableRawBufferPointer(
                        start: serializingPointer,
                        count: ownPayload.count
                    )
                )
                serializingPointer += ownPayload.count
            }

            // While convention might dictate that we keep this field set to zero for sent messages (as it is a kernel-set
            // field), we still need to be able to deserialize this raw representation back into a `MachMessage`. Thus, we
            // set it to what the kernel would set it to. The kernel allegedly ignores this field for sent messages, so it
            // should be safe to set it here. If the value is non-zero, we leave it as-is and assume it's purposeful.
            if headerPointer.pointee.msgh_size == 0 {
                // `serializingPointer` should be at the end of the payload, so we can calculate the size of the message.
                let payloadEndPointer = serializingPointer
                headerPointer.pointee.msgh_size = mach_msg_size_t(payloadEndPointer - startPointer)
            }

            // Realign the pointer after writing an arbitrarily-sized payload.
            serializingPointer = serializingPointer.alignedUp(toMultipleOf: Self.alignment)

            // Write the trailer, if it exists.
            if let ownTrailer = self.trailer {
                serializingPointer.bindMemory(to: mach_msg_max_trailer_t.self, capacity: 1)
                    .pointee = ownTrailer
            }

            // Return a pointer to the start of the buffer (which should contain the header).
            return startPointer.bindMemory(to: mach_msg_header_t.self, capacity: 1)
        }

        /// Deserializes an existing message from a header pointer.
        public nonisolated required init(headerPointer: UnsafeMutablePointer<mach_msg_header_t>) {
            // Create a mutable pointer to advance through the buffer.
            var deserializingPointer = UnsafeMutableRawPointer(headerPointer)

            // Read the header.
            self.header = headerPointer.pointee
            deserializingPointer += MemoryLayout<mach_msg_header_t>.size

            // Read the body, if it exists.
            self.body =
                switch self.header.bits.isMessageComplex {
                case false: nil
                case true:
                    Mach.MessageBody(
                        fromPointer: deserializingPointer.bindMemory(
                            to: mach_msg_body_t.self, capacity: 1
                        )
                    )
                }
            deserializingPointer += self.bodySize

            // Read the payload, if it exists.
            self.payload =
                switch self.advertisedPayloadSize {
                case 0: nil
                case let size: Data(bytes: deserializingPointer, count: size)
                }
            deserializingPointer += self.payloadSize

            // Read the trailer. The kernel places it after the message, aligned like `round_msg` in XNU, and only writes
            // as many bytes as the receive options requested, which it records in `msgh_trailer_size`. A buffer without a
            // trailer (like a serialized message without one) has a zero size here.
            deserializingPointer = deserializingPointer.alignedUp(toMultipleOf: Self.alignment)
            let trailerSize = Int(
                deserializingPointer.load(as: mach_msg_trailer_t.self).msgh_trailer_size)
            if trailerSize == 0 {
                self.trailer = nil
            } else {
                var trailer = mach_msg_max_trailer_t()
                withUnsafeMutableBytes(of: &trailer) {
                    $0.copyMemory(
                        from: UnsafeRawBufferPointer(
                            start: deserializingPointer, count: min(trailerSize, $0.count)
                        )
                    )
                }
                self.trailer = trailer
            }
        }

        /// Creates a message with a set of descriptors and a payload.
        public nonisolated required init(
            descriptors: [any MessageDescriptor]? = nil,
            payload: Data? = nil  // CHANGED: Now Data
        ) {
            self.header = mach_msg_header_t()
            if let descriptors = descriptors {
                self.body = MessageBody(descriptors: descriptors)
                self.header.bits.isMessageComplex = true
            }
            self.payload = payload
        }
    }
}

extension Mach.Message {
    /// Serializes the message and provides a pointer to it in a handler.
    public func withUnsafeSerializedMessage<T>(
        _ body: (UnsafeMutablePointer<mach_msg_header_t>) throws -> T
    ) rethrows -> T {
        let headerPointer = self.serialize()
        defer { headerPointer.deallocate() }
        return try body(headerPointer)
    }
}
