import Darwin.Mach
import Foundation
import KassHelpers

// MARK: - Descriptor
extension Mach {
    /// A descriptor for a message body.
    public protocol MessageDescriptor {}
}

extension Mach.MessageDescriptor {
    /// The size of the descriptor in bytes.
    public static var size: Int { MemoryLayout<Self>.size }

    /// The size of the descriptor in bytes.
    public var size: Int { MemoryLayout<Self>.size }
}

// MARK: - Descriptor Type
extension Mach {
    /// A descriptor type.
    public struct MessageDescriptorType: KassHelpers.OptionEnum {
        /// The raw descriptor type.
        public let rawValue: mach_msg_descriptor_type_t

        /// Represents a raw descriptor type.
        public init(rawValue: mach_msg_descriptor_type_t) { self.rawValue = rawValue }

        /// Whether the descriptor type is a valid type.
        public var isValid: Bool {
            switch self {
            case .port, .ool, .oolPorts, .oolVolatile, .guardedPort: return true
            default: return false
            }
        }

        /// The port descriptor type.
        public static let port = Self(
            rawValue: mach_msg_descriptor_type_t(MACH_MSG_PORT_DESCRIPTOR)
        )

        /// The OOL descriptor type.
        public static let ool = Self(
            rawValue: mach_msg_descriptor_type_t(MACH_MSG_OOL_DESCRIPTOR)
        )

        /// The OOL ports descriptor type.
        public static let oolPorts = Self(
            rawValue: mach_msg_descriptor_type_t(MACH_MSG_OOL_PORTS_DESCRIPTOR)
        )

        /// The volatile OOL descriptor type.
        public static let oolVolatile = Self(
            rawValue: mach_msg_descriptor_type_t(MACH_MSG_OOL_VOLATILE_DESCRIPTOR)
        )

        /// The guarded port descriptor type.
        public static let guardedPort = Self(
            rawValue: mach_msg_descriptor_type_t(MACH_MSG_GUARDED_PORT_DESCRIPTOR)
        )

        /// The struct type for the raw descriptor type.
        internal var structType: any Mach.MessageDescriptor.Type {
            switch self {
            case .port: return mach_msg_port_descriptor_t.self
            case .ool: return mach_msg_ool_descriptor_t.self
            case .oolPorts: return mach_msg_ool_ports_descriptor_t.self
            case .oolVolatile: return mach_msg_ool_descriptor_t.self
            case .guardedPort: return mach_msg_guarded_port_descriptor_t.self
            default: fatalError("Invalid descriptor type: \(self)")
            }
        }
    }
}

// MARK: - Port Descriptor
/// A port descriptor.
extension mach_msg_port_descriptor_t: Mach.MessageDescriptor {
    /// The port.
    public var port: Mach.Port {
        get { Mach.Port(named: self.name) }
        set { self.name = newValue.name }
    }

    /// The port disposition.
    public var portDisposition: Mach.PortDisposition {
        get { Mach.PortDisposition(rawValue: self.disposition) }
        set { self.disposition = newValue.rawValue }
    }

    /// Creates a new port descriptor.
    public init(port: Mach.Port, disposition: Mach.PortDisposition) {
        self.init(
            name: port.name,
            pad1: 0, pad2: 0,
            disposition: disposition.rawValue,
            type: Mach.MessageDescriptorType.port.rawValue
        )
    }
}

// MARK: - Port Guard Flag
extension Mach {
    /// Flags for guarding a port in a message.
    public struct MessagePortGuardFlags: OptionSet, Sendable {
        /// The raw flag value.
        public let rawValue: mach_msg_guard_flags_t

        /// Represents a raw flag value.
        public init(rawValue: mach_msg_guard_flags_t) { self.rawValue = rawValue }

        public static let immovableReceive = Self(
            rawValue: mach_msg_guard_flags_t(MACH_MSG_GUARD_FLAGS_IMMOVABLE_RECEIVE)
        )

        public static let unguardedOnSend = Self(
            rawValue: mach_msg_guard_flags_t(MACH_MSG_GUARD_FLAGS_UNGUARDED_ON_SEND)
        )
    }
}

// MARK: - Guarded Port
/// A guarded port descriptor.
extension mach_msg_guarded_port_descriptor_t: Mach.MessageDescriptor {
    /// The port.
    public var port: Mach.Port {
        get { Mach.Port(named: self.name) }
        set { self.name = newValue.name }
    }

    /// The port disposition.
    public var portDisposition: Mach.PortDisposition {
        get { Mach.PortDisposition(rawValue: self.disposition) }
        set { self.disposition = newValue.rawValue }
    }

    /// Creates a new port descriptor.
    public init(
        port: Mach.Port, disposition: Mach.PortDisposition, context: mach_port_context_t = 0,
        guardFlags: Mach.MessagePortGuardFlags = []
    ) {
        self.init(
            context: context,
            flags: guardFlags.rawValue,
            disposition: disposition.rawValue,
            type: Mach.MessageDescriptorType.guardedPort.rawValue,
            name: port.name
        )
    }
}

// MARK: - OOL Copy Option
extension Mach {
    /// A copy option for out-of-line descriptors.
    public struct OOLDescriptorCopyOption: KassHelpers.OptionEnum {
        /// The raw copy option.
        public let rawValue: mach_msg_copy_options_t

        /// Represents a raw copy option.
        public init(rawValue: mach_msg_copy_options_t) { self.rawValue = rawValue }

        public static let physical = Self(rawValue: mach_msg_copy_options_t(MACH_MSG_PHYSICAL_COPY))
        public static let virtual = Self(rawValue: mach_msg_copy_options_t(MACH_MSG_VIRTUAL_COPY))
        public static let allocate = Self(rawValue: mach_msg_copy_options_t(MACH_MSG_ALLOCATE))
        public static let overwrite = Self(rawValue: mach_msg_copy_options_t(MACH_MSG_OVERWRITE))
    }
}

// MARK: - OOL Descriptor
/// An out-of-line data descriptor.
extension mach_msg_ool_descriptor_t: Mach.MessageDescriptor {
    /// The copy option.
    public var copyOption: Mach.OOLDescriptorCopyOption {
        get { Mach.OOLDescriptorCopyOption(rawValue: self.copy) }
        set { self.copy = newValue.rawValue }
    }

    /// The data of the descriptor.
    public var data: Data? {
        address.map {
            Data(bytes: $0, count: Int(size))
        }
    }

    /// Whether to deallocate the data on send.
    public var deallocateOnSend: Bool {
        get { deallocate != 0 }
        set { deallocate = newValue ? 1 : 0 }
    }

    /// Whether the data is volatile.
    /// - Warning: This property accessor will crash the program if the descriptor type is not `.ool` or `.oolVolatile`.
    public var isVolatile: Bool {
        get {
            switch type {
            case Mach.MessageDescriptorType.oolVolatile.rawValue: return true
            case Mach.MessageDescriptorType.ool.rawValue: return false
            default: fatalError("Invalid OOL descriptor type: \(type)")
            }
        }
        set {
            type =
                newValue
                ? Mach.MessageDescriptorType.oolVolatile.rawValue
                : Mach.MessageDescriptorType.ool.rawValue
        }
    }

    /// Creates a new OOL descriptor.
    /// - Important: The data is copied into a new virtual memory allocation in the current task, which the descriptor
    /// points to. If `deallocateOnSend` is false, deallocating it (with `vm_deallocate`) is the responsibility of the
    /// caller. If it's true, the kernel deallocates it when the message is sent.
    public init(
        data: Data?, copyOption: Mach.OOLDescriptorCopyOption = .virtual,
        deallocateOnSend: Bool = false, volatile: Bool = false
    ) throws {
        guard let actualData = data, !actualData.isEmpty else {
            self.init(
                address: nil,
                deallocate: deallocateOnSend ? 1 : 0,
                copy: copyOption.rawValue,
                pad1: 0,
                type: volatile
                    ? Mach.MessageDescriptorType.oolVolatile.rawValue
                    : Mach.MessageDescriptorType.ool.rawValue,
                size: 0
            )
            return
        }
        // The descriptor needs memory that outlives this call, and that the kernel can unmap when deallocating on send
        // (it removes the whole page range from the task), so we can't point it at the data's own storage.
        var pointer: UnsafeRawPointer? = nil
        try Mach.Task.current.vm.allocate(
            &pointer, size: mach_vm_size_t(actualData.count), flags: .anywhere
        )
        let address = UnsafeMutableRawPointer(mutating: pointer)
        actualData.copyBytes(
            to: UnsafeMutableRawBufferPointer(start: address, count: actualData.count)
        )
        self.init(
            address: address,
            deallocate: deallocateOnSend ? 1 : 0,
            copy: copyOption.rawValue,
            pad1: 0,
            type: volatile
                ? Mach.MessageDescriptorType.oolVolatile.rawValue
                : Mach.MessageDescriptorType.ool.rawValue,
            size: mach_msg_size_t(actualData.count)
        )
    }
}

// MARK: - OOL Ports Descriptor
/// An out-of-line ports descriptor.
extension mach_msg_ool_ports_descriptor_t: Mach.MessageDescriptor {
    /// The ports.
    public var ports: [Mach.Port] {
        guard let address = self.address else { return [] }
        let portsBuffer = UnsafeBufferPointer(
            start: address.bindMemory(to: mach_port_t.self, capacity: Int(self.count)),
            count: Int(self.count)
        )
        return portsBuffer.map { Mach.Port(named: $0) }
    }

    /// Sets the ports.
    /// - Important: The port names are copied into a new virtual memory allocation in the current task, which the
    /// descriptor points to. If `deallocateOnSend` is false, deallocating it (with `vm_deallocate`) is the
    /// responsibility of the caller. If it's true, the kernel deallocates it when the message is sent (it deallocates
    /// the whole page range, so the names can't share memory with anything else). The previous allocation, and the
    /// rights for the ports in it, are not deallocated.
    public mutating func setPorts(_ ports: [Mach.Port]) throws {
        guard !ports.isEmpty else {
            self.address = nil
            self.count = 0
            return
        }
        var pointer: UnsafeRawPointer? = nil
        try Mach.Task.current.vm.allocate(
            &pointer, size: mach_vm_size_t(ports.count * MemoryLayout<mach_port_t>.stride),
            flags: .anywhere
        )
        let portsPointer = UnsafeMutableRawPointer(mutating: pointer)!
            .bindMemory(to: mach_port_t.self, capacity: ports.count)
        portsPointer.initialize(from: ports.map(\.name), count: ports.count)
        self.address = UnsafeMutableRawPointer(portsPointer)
        self.count = mach_msg_size_t(ports.count)
    }

    /// The disposition.
    public var portsDisposition: Mach.PortDisposition {
        get { Mach.PortDisposition(rawValue: self.disposition) }
        set { self.disposition = newValue.rawValue }
    }

    /// Whether to deallocate the ports on send.
    public var deallocateOnSend: Bool {
        get { self.deallocate != 0 }
        set { self.deallocate = newValue ? 1 : 0 }
    }

    /// The copy method.
    public var copyMethod: Mach.OOLDescriptorCopyOption {
        get { Mach.OOLDescriptorCopyOption(rawValue: self.copy) }
        set { self.copy = newValue.rawValue }
    }

    /// Creates a new OOL ports descriptor.
    /// - Important: See ``setPorts(_:)`` for who deallocates the port names.
    public init(
        ports: [Mach.Port], disposition: Mach.PortDisposition,
        copyMethod: Mach.OOLDescriptorCopyOption,
        deallocateOnSend: Bool = false
    ) throws {
        self.init(
            address: nil,
            deallocate: deallocateOnSend ? 1 : 0,
            copy: copyMethod.rawValue,
            disposition: disposition.rawValue,
            type: Mach.MessageDescriptorType.oolPorts.rawValue,
            count: mach_msg_size_t(ports.count)
        )
        try self.setPorts(ports)
    }
}

// MARK: - Descriptor Iterator
extension Mach {
    /// An iterator for a set of message descriptors.
    fileprivate struct MessageDescriptorIterator: IteratorProtocol {
        /// The element type.
        public typealias Element = any Mach.MessageDescriptor

        /// The count of descriptors.
        private let count: Int

        /// The current index.
        private var index: Int = 0

        /// The current descriptor pointer.
        /// - Note: Each descriptor structure can be cast as a `mach_msg_type_descriptor_t` to get the type.
        private var pointer: UnsafePointer<mach_msg_type_descriptor_t>

        /// Creates an iterator for a set of descriptor pointers.
        init(bodyPointer: UnsafePointer<mach_msg_body_t>) {
            self.count = Int(bodyPointer.pointee.msgh_descriptor_count)
            self.pointer = UnsafeRawPointer(bodyPointer + 1)
                .bindMemory(to: mach_msg_type_descriptor_t.self, capacity: 1)
        }

        /// Deserializes a descriptor from a pointer.
        /// - Note: This has to be a separate function because the type of the descriptor is not known at compile time.
        private static func deserialize<DescriptorType: Mach.MessageDescriptor>(
            type: DescriptorType.Type,
            fromPointer descriptorPointer: UnsafePointer<mach_msg_type_descriptor_t>
        ) -> DescriptorType { UnsafeRawPointer(descriptorPointer).load(as: DescriptorType.self) }

        /// Advances to the next descriptor and returns it, or `nil` if there are no more descriptors.
        /// - Warning: This function also returns `nil` if the type of the next descriptor is invalid.
        public mutating func next() -> Element? {
            guard self.index < self.count else { return nil }  // No more descriptors.
            let rawDescriptorType = self.pointer.pointee.type
            let descriptorType = Mach.MessageDescriptorType(rawValue: rawDescriptorType)
            guard descriptorType.isValid else { return nil }
            let descriptorPointer = self.pointer
            self.pointer = (UnsafeRawPointer(self.pointer) + descriptorType.structType.size)
                .bindMemory(to: mach_msg_type_descriptor_t.self, capacity: 1)
            self.index += 1
            return Self.deserialize(type: descriptorType.structType, fromPointer: descriptorPointer)
        }
    }
}

// MARK: - Body
extension Mach {
    /// A body of message descriptors.
    public struct MessageBody {
        /// The descriptors in the body.
        public var descriptors: [any Mach.MessageDescriptor]

        /// The total size of the body in bytes.
        internal var totalSize: Int {
            MemoryLayout<mach_msg_body_t>.size + self.descriptors.reduce(0) { $0 + $1.size }
        }

        /// Allocates a buffer for the body, copies the count and descriptors into it, and returns a pointer to the buffer.
        /// - Warning: Deallocation is the responsibility of the caller.
        public func serialize() -> UnsafePointer<mach_msg_body_t> {
            let startPointer = UnsafeMutableRawPointer.allocate(
                byteCount: self.totalSize,
                alignment: MemoryLayout<mach_msg_body_t>.alignment
            )
            startPointer.initializeMemory(as: UInt8.self, repeating: 0, count: self.totalSize)
            let bodyPointer = startPointer.bindMemory(to: mach_msg_body_t.self, capacity: 1)
            bodyPointer.pointee.msgh_descriptor_count = mach_msg_size_t(self.descriptors.count)
            var descriptorPointer = startPointer + MemoryLayout<mach_msg_body_t>.size
            for descriptor in self.descriptors {
                withUnsafeBytes(of: descriptor) { descriptorBytes in
                    // If we defined `descriptors` correctly, this should never happen, but we'll check anyway.
                    guard let baseAddress = descriptorBytes.baseAddress
                    else { fatalError("Descriptor pointer is nil.") }

                    // If we defined `size` correctly, this should never happen, but we'll check anyway.
                    guard descriptor.size == descriptorBytes.count
                    else { fatalError("Descriptor size mismatch.") }

                    // If we defined `size` and `totalSize` correctly, this should never happen, but we'll check anyway.
                    guard (descriptorPointer + descriptor.size) <= (startPointer + self.totalSize)
                    else { fatalError("Descriptor overflow.") }

                    // Now that we've checked everything, we can safely copy the descriptor.
                    descriptorPointer.copyMemory(
                        from: baseAddress, byteCount: descriptorBytes.count
                    )

                    // Finally, we advance the pointer.
                    descriptorPointer += descriptor.size
                }
            }
            return UnsafePointer(startPointer.bindMemory(to: mach_msg_body_t.self, capacity: 1))
        }

        /// Creates a new message body with a list of descriptors.
        public init(descriptors: [any Mach.MessageDescriptor]) {
            self.descriptors = descriptors
        }

        /// Represents an existing body.
        /// - Warning: The resulting body may be invalid if any of the descriptors are not valid.
        public init(fromPointer: UnsafePointer<mach_msg_body_t>) {
            var descriptors: [any Mach.MessageDescriptor] = []
            var iterator = Mach.MessageDescriptorIterator(bodyPointer: fromPointer)
            while let descriptor = iterator.next() { descriptors.append(descriptor) }
            self.descriptors = descriptors
        }
    }
}

extension Mach.MessageBody {
    /// Serializes the body and provides a pointer to it in a handler.
    public func withUnsafeSerializedBody<T>(
        _ bodyHandler: (UnsafePointer<mach_msg_body_t>) throws -> T
    ) rethrows -> T {
        let bodyPointer = self.serialize()
        defer { bodyPointer.deallocate() }
        return try bodyHandler(bodyPointer)
    }
}

extension Mach.MessageDescriptor where Self == mach_msg_port_descriptor_t {
    static func port(_ port: Mach.Port, disposition: Mach.PortDisposition)
        -> mach_msg_port_descriptor_t
    {
        mach_msg_port_descriptor_t(
            port: port, disposition: disposition
        )
    }
}

extension Mach.MessageDescriptor where Self == mach_msg_guarded_port_descriptor_t {
    static func guardedPort(
        _ port: Mach.Port, disposition: Mach.PortDisposition, context: mach_port_context_t = 0,
        guardFlags: Mach.MessagePortGuardFlags = []
    )
        -> mach_msg_guarded_port_descriptor_t
    {
        mach_msg_guarded_port_descriptor_t(
            port: port, disposition: disposition, context: context, guardFlags: guardFlags
        )
    }
}

extension Mach.MessageDescriptor where Self == mach_msg_ool_descriptor_t {
    static func ool(
        _ data: Data, copyOption: Mach.OOLDescriptorCopyOption = .virtual,
        deallocateOnSend: Bool = false, volatile: Bool = false
    ) throws
        -> mach_msg_ool_descriptor_t
    {
        try mach_msg_ool_descriptor_t(
            data: data, copyOption: copyOption, deallocateOnSend: deallocateOnSend,
            volatile: volatile
        )
    }
}

extension Mach.MessageDescriptor where Self == mach_msg_ool_ports_descriptor_t {
    static func oolPorts(
        _ ports: [Mach.Port], disposition: Mach.PortDisposition,
        copyMethod: Mach.OOLDescriptorCopyOption,
        deallocateOnSend: Bool = false
    ) throws
        -> mach_msg_ool_ports_descriptor_t
    {
        try mach_msg_ool_ports_descriptor_t(
            ports: ports, disposition: disposition, copyMethod: copyMethod,
            deallocateOnSend: deallocateOnSend
        )
    }
}
