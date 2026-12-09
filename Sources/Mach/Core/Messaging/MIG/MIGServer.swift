import Darwin.Mach
import Foundation

extension Mach {
    /// A handler for a MIG server routine.
    public struct MIGServerRoutineHandler {
        /// The handler, which parses the received message as the routine's request type.
        let untypedHandler: (UnsafeMutablePointer<mach_msg_header_t>) throws -> Mach.Message

        /// Initializes a new routine handler.
        public init<RequestPayload: Mach.MIGPayload, ReplyPayload: Mach.MIGPayload>(
            expectingDescriptorTypes: [any Mach.MessageDescriptor.Type]? = nil,
            expectingAdditionalPredicate:
                ((Mach.MIGRequest<RequestPayload>) -> Bool)? = nil,
            _ typedHandler:
                @escaping (Mach.MIGRequest<RequestPayload>) throws -> Mach.MIGReply<ReplyPayload>
        ) {
            self.untypedHandler = { incomingMessageHeader in
                let typedMessage = Mach.MIGRequest<RequestPayload>(
                    headerPointer: incomingMessageHeader)
                guard
                    // If the payload type is not Never, it should have been recovered
                    //  from the above initializer. If it is Never, it should be nil.
                    ((RequestPayload.self != Never.self) == (typedMessage.typedPayload != nil))
                        // We need to check if the descriptors are of the expected types.
                        && (typedMessage.body?.descriptors.enumerated()
                            .allSatisfy {
                                index, descriptor in
                                type(of: descriptor) == expectingDescriptorTypes?[index]
                            }
                            // If we're short-circuiting here, there were no descriptors, so we
                            //  now need to check if that's what we were expecting.
                            ?? (expectingDescriptorTypes == nil))
                        // We need to check if the additional predicate is satisfied.
                        && ((expectingAdditionalPredicate?(typedMessage) ?? true) == true)

                else {
                    // If any of the above checks fail, we tell the
                    //  client that their arguments were invalid.
                    return Mach.MIGReply(
                        typedPayload: Mach.MIGReturnCodePayload(returnCode: MIG_BAD_ARGUMENTS))

                }
                return try typedHandler(typedMessage)
            }
        }
    }

    /// A server for MIG requests.
    open class MIGServer: Mach.Port {
        /// The base routine ID for the local MIG subsystem.
        open var baseRoutineID: mach_msg_id_t

        /// The handlers for the routines.
        /// - Important: These should be ordered by the routine ID.
        open var routinesHandlers: [MIGServerRoutineHandler?]

        /// Represents an existing MIG server port.
        public required init(
            named name: mach_port_name_t, baseRoutineID: mach_msg_id_t,
            routinesHandlers: [MIGServerRoutineHandler?] = []
        ) {
            self.routinesHandlers = routinesHandlers
            self.baseRoutineID = baseRoutineID
            super.init(named: name)
        }

        @available(*, unavailable, message: "Use `init(named:baseRoutineID:)` instead.")
        public required init(named name: mach_port_name_t, inNameSpaceOf task: Mach.Task = .current)
        {
            self.baseRoutineID = 0
            self.routinesHandlers = []
            super.init(named: name)
        }

        /// Gets the reply for an incoming message.
        private func getReplyFor(
            incomingMessageHeader: UnsafeMutablePointer<mach_msg_header_t>
        ) -> Mach.Message {
            let routineIndex = incomingMessageHeader.pointee.msgh_id - self.baseRoutineID
            guard
                self.routinesHandlers.indices.contains(Int(routineIndex)),
                let routineHandler = self.routinesHandlers[Int(routineIndex)]
            else {
                // If we don't have a handler for the routine, we tell
                //  the client that their routine ID was invalid.
                return Mach.MIGReply(
                    typedPayload: Mach.MIGReturnCodePayload(returnCode: MIG_BAD_ID))
            }
            do { return try routineHandler.untypedHandler(incomingMessageHeader) } catch {
                let errorCode = (error as NSError).code
                return Mach.MIGReply(
                    typedPayload: Mach.MIGReturnCodePayload(returnCode: Int32(errorCode)))
            }
        }

        /// Replies to an incoming message.
        private func replyTo(incomingMessageHeader: UnsafeMutablePointer<mach_msg_header_t>) throws
        {
            let replyMessage = self.getReplyFor(incomingMessageHeader: incomingMessageHeader)
            replyMessage.header.msgh_id = incomingMessageHeader.pointee.msgh_id + 100
            try Mach.Message.send(
                replyMessage,
                // We send the reply message to the port that sent the request.
                to: incomingMessageHeader.pointee.remotePort,
                // We move back our send-once right to the sender.
                withDisposition: .moveSendOnce
            )
        }

        /// A thread that listens for incoming messages and replies to them.
        private class MIGServerThread: Foundation.Thread {
            /// The server to listen for.
            private let server: Mach.MIGServer

            /// The error handler to call on errors.
            private let errorHandler: ((Error) -> Void)?

            /// The options for receiving messages.
            private let receiveOptions: Mach.MessageOptions

            /// Initializes the server thread.
            init(
                server: Mach.MIGServer, errorHandler: ((Error) -> Void)?,
                receiveOptions: Mach.MessageOptions
            ) {
                self.server = server
                self.errorHandler = errorHandler
                self.receiveOptions = receiveOptions
            }

            /// Listens for incoming messages and replies to them.
            override func main() {
                // We receive into a raw buffer (reused for every request) instead of a `Mach.Message`, because the
                // request type depends on the routine ID. Each routine's handler parses the buffer as its own type.
                let bufferSize = Mach.Message.maxReceiveSize
                let buffer = UnsafeMutableRawPointer.allocate(
                    byteCount: bufferSize, alignment: MemoryLayout<mach_msg_header_t>.alignment
                )
                defer { buffer.deallocate() }
                let incomingMessageHeader = buffer.bindMemory(
                    to: mach_msg_header_t.self, capacity: 1)
                while true {
                    do {
                        try Mach.Message.message(
                            incomingMessageHeader,
                            options: receiveOptions.subtracting(.send).union(.receive),
                            sendSize: 0, receiveSize: mach_msg_size_t(bufferSize),
                            receivePort: server, timeout: MACH_MSG_TIMEOUT_NONE,
                            notifyPort: Mach.Port.Nil
                        )
                        try server.replyTo(incomingMessageHeader: incomingMessageHeader)
                    } catch { errorHandler?(error) }
                }
            }
        }

        /// Starts listening for incoming messages and returns the listener thread.
        /// - Important: Errors passed to the handler may originate in either
        ///      the receiving of a message or the sending of a reply.
        public func startListening(
            _ errorHandler: ((Error) -> Void)? = nil,
            receiveOptions: Mach.MessageOptions = []
        ) -> Foundation.Thread {
            let listenerThread = MIGServerThread(
                server: self,
                errorHandler: errorHandler,
                receiveOptions: receiveOptions
            )
            listenerThread.start()
            return listenerThread
        }
    }
}

extension Mach.ServerInitializableByServiceName where Self: Mach.MIGServer {
    /// Registers a MIG server for the given service name.
    public init(serviceName: String, baseRoutineID: mach_msg_id_t) throws {
        try self.init(serviceName: serviceName)
        self.baseRoutineID = baseRoutineID
    }
}
