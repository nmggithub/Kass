import Darwin.Mach

extension Mach {
    /// A service port.
    public class ServicePort: Mach.Port {
        /// Constructs a service port.
        /// - Important: This is only allowed for the init system.
        public static func construct(
            _ serviceName: String, domainType: UInt8,
            context: mach_port_context_t? = nil,
            in task: Mach.Task = .current,
            limits: mach_port_limits_t = mach_port_limits_t(),
            flags: consuming Mach.PortConstructFlags = []
        ) throws -> Self {
            // The buffer must hold the UTF-8 bytes plus a trailing null.
            guard serviceName.utf8.count < MACH_SERVICE_PORT_INFO_STRING_NAME_MAX_BUF_LEN else {
                fatalError("Service name is too long.")
            }
            flags.insert(.servicePort)
            let servicePortInfoPointer = mach_service_port_info_t.allocate(capacity: 1)
            servicePortInfoPointer.pointer(to: \.mspi_string_name)?.withMemoryRebound(
                to: CChar.self, capacity: Int(MACH_SERVICE_PORT_INFO_STRING_NAME_MAX_BUF_LEN)
            ) { let _ = strcpy($0, serviceName) }
            var options = mach_port_options_t()
            options.service_port_info = servicePortInfoPointer
            options.mpl = limits
            options.flags = UInt32(flags.rawValue)
            return try Self.construct(options: options, context: context, inNameSpaceOf: task)
        }

        /// If the service port is throttled.
        public var isThrottled: Bool {
            get throws { try self.attributes.get(.throttled, as: boolean_t.self) == 1 }
        }

        /// Sets the service port throttling status.
        public func setIsThrottled(to value: Bool) throws {
            try self.attributes.set(.throttled, to: value ? 1 : 0)
        }
    }
}
