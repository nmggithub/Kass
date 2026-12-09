import Darwin.Mach
import KassC.MessagePrivate
import KassHelpers

extension Mach {
    /// Options for sending and receiving messages.
    public struct MessageOptions: OptionSet, Sendable {
        /// The raw option value.
        public let rawValue: mach_msg_option_t

        /// Represents an option with a raw value.
        public init(rawValue: mach_msg_option_t) { self.rawValue = rawValue }

        public static let send = Self(rawValue: MACH_SEND_MSG)
        public static let receive = Self(rawValue: MACH_RCV_MSG)
        public static let receiveLarge = Self(rawValue: MACH_RCV_LARGE)
        public static let receiveLargeIdentity = Self(rawValue: MACH_RCV_LARGE_IDENTITY)
        public static let sendTimeout = Self(rawValue: MACH_SEND_TIMEOUT)
        public static let sendOverride = Self(rawValue: MACH_SEND_OVERRIDE)
        public static let sendInterrupt = Self(rawValue: MACH_SEND_INTERRUPT)
        public static let sendNotify = Self(rawValue: MACH_SEND_NOTIFY)
        public static let sendFilterNonfatal = Self(rawValue: MACH_SEND_FILTER_NONFATAL)
        public static let sendTrailer = Self(rawValue: MACH_SEND_TRAILER)
        public static let sendNoImportance = Self(rawValue: MACH_SEND_NOIMPORTANCE)
        /// - Note: This is another name for ``sendNoImportance``, with the same value.
        public static let sendNoDenap = Self(rawValue: MACH_SEND_NODENAP)
        public static let sendSyncOverride = Self(rawValue: MACH_SEND_SYNC_OVERRIDE)
        public static let sendPropagateQOS = Self(rawValue: MACH_SEND_PROPAGATE_QOS)
        public static let sendSyncBootstrapCheckin = Self(
            rawValue: MACH_SEND_SYNC_BOOTSTRAP_CHECKIN
        )
        public static let receiveTimeout = Self(rawValue: MACH_RCV_TIMEOUT)
        public static let receiveInterrupt = Self(rawValue: MACH_RCV_INTERRUPT)
        public static let receiveVoucher = Self(rawValue: MACH_RCV_VOUCHER)
        public static let receiveGuardedDesc = Self(rawValue: MACH_RCV_GUARDED_DESC)
        public static let receiveSyncWait = Self(rawValue: MACH_RCV_SYNC_WAIT)
        public static let receiveSyncPeek = Self(rawValue: MACH_RCV_SYNC_PEEK)
        public static let strictReply = Self(rawValue: MACH_MSG_STRICT_REPLY)
    }
}

extension Mach {
    /// Options for sending and receiving messages with `mach_msg2` (see ``Mach/Message/message2(_:options:header:sendSize:receiveSize:receivePort:timeout:priority:)``).
    /// - Note: The lower 32 bits are the same as ``Mach/MessageOptions``, which can be converted with ``init(_:)``.
    public struct MessageOptions64: OptionSet, Sendable {
        /// The raw option value.
        public let rawValue: UInt64

        /// Represents an option with a raw value.
        public init(rawValue: UInt64) { self.rawValue = rawValue }

        /// Represents the options for `mach_msg` as options for `mach_msg2`.
        public init(_ options: Mach.MessageOptions) {
            self.init(rawValue: UInt64(UInt32(bitPattern: options.rawValue)))
        }

        // The options shared with `mach_msg` (like `MACH64_SEND_MSG` for `MACH_SEND_MSG`).
        public static let send = Self(.send)
        public static let receive = Self(.receive)
        public static let receiveLarge = Self(.receiveLarge)
        public static let receiveLargeIdentity = Self(.receiveLargeIdentity)
        public static let sendTimeout = Self(.sendTimeout)
        public static let sendOverride = Self(.sendOverride)
        public static let sendInterrupt = Self(.sendInterrupt)
        public static let sendNotify = Self(.sendNotify)
        public static let sendFilterNonfatal = Self(.sendFilterNonfatal)
        public static let sendTrailer = Self(.sendTrailer)
        public static let sendNoImportance = Self(.sendNoImportance)
        /// - Note: This is another name for ``sendNoImportance``, with the same value.
        public static let sendNoDenap = Self(.sendNoDenap)
        public static let sendSyncOverride = Self(.sendSyncOverride)
        public static let sendPropagateQOS = Self(.sendPropagateQOS)
        public static let sendSyncBootstrapCheckin = Self(.sendSyncBootstrapCheckin)
        public static let receiveTimeout = Self(.receiveTimeout)
        public static let receiveInterrupt = Self(.receiveInterrupt)
        public static let receiveVoucher = Self(.receiveVoucher)
        public static let receiveGuardedDesc = Self(.receiveGuardedDesc)
        public static let receiveSyncWait = Self(.receiveSyncWait)
        public static let receiveSyncPeek = Self(.receiveSyncPeek)
        public static let strictReply = Self(.strictReply)

        // The options only for `mach_msg2`.

        /// The message (and its data) is sent and received as vectors of `mach_msg_vector_t`.
        public static let vector = Self(rawValue: mach_msg_option64_t.MACH64_MSG_VECTOR.rawValue)

        /// The message is sent to a kernel object.
        /// - Important: The kernel requires kernel object calls to both send and receive.
        public static let kernelObjectCall = Self(
            rawValue: mach_msg_option64_t.MACH64_SEND_KOBJECT_CALL.rawValue
        )

        /// The message is sent to a message queue.
        /// - Note: This is what `mach_msg` uses (along with libdispatch voucher handling `mach_msg2` doesn't do).
        public static let messageQueueCall = Self(
            rawValue: mach_msg_option64_t.MACH64_SEND_MQ_CALL.rawValue
        )

        /// The message's destination is unknown.
        /// - Note: The kernel documents this as only used by old simulators.
        public static let sendAny = Self(rawValue: mach_msg_option64_t.MACH64_SEND_ANY.rawValue)

        /// The message is sent to a DriverKit object.
        public static let driverKitCall = Self(
            rawValue: mach_msg_option64_t.MACH64_SEND_DK_CALL.rawValue
        )
    }
}

extension Mach {
    /// A type of trailer to receive with a message.
    public struct TrailerType: KassHelpers.NamedOptionEnum {
        /// The name of the type, if it can be determined.
        public var name: String?

        /// Represents a trailer type with an optional name.
        public init(name: String?, rawValue: mach_msg_trailer_type_t) {
            self.name = name
            self.rawValue = rawValue
        }

        /// The raw value of the trailer type, shifted into place (like `MACH_RCV_TRAILER_TYPE`).
        /// - Note: This may also include trailer elements the type was combined with (like `MACH_RCV_TRAILER_ELEMENTS`).
        public let rawValue: mach_msg_trailer_type_t

        /// All known trailer types.
        public static let allCases: [Self] = [.format0]

        public static let format0 = Self(
            name: "format0",
            rawValue: mach_msg_trailer_type_t(MACH_MSG_TRAILER_FORMAT_0) << 28
        )
    }
}
extension Mach.MessageOptions {
    public static func receiveTrailerType(_ type: Mach.TrailerType) -> Self {
        Self(rawValue: mach_msg_option_t(type.rawValue))
    }
}

extension Mach {
    /// The trailer elements to receive with a message.
    /// - Note: This is a level, not a set of flags: each level includes the elements of the levels below it.
    public struct TrailerElements: KassHelpers.NamedOptionEnum {
        /// The name of the elements, if it can be determined.
        public var name: String?

        /// Represents trailer elements with an optional name.
        public init(name: String?, rawValue: mach_msg_trailer_type_t) {
            self.name = name
            self.rawValue = rawValue
        }

        /// The raw value of the trailer elements, shifted into place (like `MACH_RCV_TRAILER_ELEMENTS`).
        /// - Note: This is defined as a `mach_msg_trailer_type_t` for better compatibility with `mach_port_peek` API.
        public let rawValue: mach_msg_trailer_type_t

        /// All known trailer elements.
        public static let allCases: [Self] = [
            .null, .sequenceNumber, .sender, .audit, .context, .mac, .labels,
        ]

        public static let null = Self(
            name: "null",
            rawValue: mach_msg_trailer_type_t(MACH_RCV_TRAILER_NULL) << 24
        )

        public static let sequenceNumber = Self(
            name: "sequenceNumber",
            rawValue: mach_msg_trailer_type_t(MACH_RCV_TRAILER_SEQNO) << 24
        )

        public static let sender = Self(
            name: "sender",
            rawValue: mach_msg_trailer_type_t(MACH_RCV_TRAILER_SENDER) << 24
        )

        public static let audit = Self(
            name: "audit",
            rawValue: mach_msg_trailer_type_t(MACH_RCV_TRAILER_AUDIT) << 24
        )

        public static let context = Self(
            name: "context",
            rawValue: mach_msg_trailer_type_t(MACH_RCV_TRAILER_CTX) << 24
        )

        public static let mac = Self(
            name: "mac",
            // Despite the difference in naming, this *is* the correct constant.
            rawValue: mach_msg_trailer_type_t(MACH_RCV_TRAILER_AV) << 24
        )

        public static let labels: Self = Self(
            name: "labels",
            rawValue: mach_msg_trailer_type_t(MACH_RCV_TRAILER_LABELS) << 24
        )
    }
}

extension Mach.MessageOptions {
    public static func receiveTrailerElements(_ elements: Mach.TrailerElements) -> Self {
        Self(rawValue: mach_msg_option_t(elements.rawValue))
    }
}

extension Mach.MessageOptions64 {
    public static func receiveTrailerType(_ type: Mach.TrailerType) -> Self {
        Self(.receiveTrailerType(type))
    }

    public static func receiveTrailerElements(_ elements: Mach.TrailerElements) -> Self {
        Self(.receiveTrailerElements(elements))
    }
}

extension Mach.TrailerType {
    init(_ type: Self, withElements elements: Mach.TrailerElements) {
        self.init(
            name: type.name,
            rawValue: type.rawValue | elements.rawValue
        )
    }
}
