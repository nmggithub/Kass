#if os(macOS)
    import Darwin.POSIX
    import KassC.ProcInfoPrivate
    import KassHelpers

    extension BSD {
        /// A flavor of dynamic queue info.
        public struct ProcDynamicQueueInfoFlavor: KassHelpers.NamedOptionEnum {
            /// The name of the flavor, if it can be determined.
            public var name: String?

            /// Represents a flavor of dynamic queue info with an optional name.
            public init(name: String?, rawValue: Int32) {
                self.name = name
                self.rawValue = rawValue
            }

            /// The raw value of the flavor.
            public let rawValue: Int32

            /// All known flavors of dynamic queue info.
            public static let allCases: [Self] = [.info, .extInfo]

            public static let info = Self(
                name: "info", rawValue: PROC_PIDDYNKQUEUE_INFO
            )

            public static let extInfo = Self(
                name: "extInfo", rawValue: PROC_PIDDYNKQUEUE_EXTINFO
            )
        }

        /// A dynamic queue (workloop) in a process.
        public struct ProcDynamicQueue {
            internal let pid: pid_t
            internal let id: kqueue_id_t

            /// Gets information about the dynamic queue.
            @discardableResult
            public func info(
                flavor: BSD.ProcDynamicQueueInfoFlavor,
                bufferPointer: UnsafeMutableRawBufferPointer
            ) throws -> Int32 {
                try BSD.Proc.info(
                    forPID: self.pid, call: .pidDynamicKQueueInfo,
                    flavor: flavor.rawValue, arg: self.id,
                    bufferPointer: bufferPointer
                )
            }

            /// Gets information about the dynamic queue and returns it as a specific type.
            public func info<DataType: BitwiseCopyable>(
                flavor: BSD.ProcDynamicQueueInfoFlavor,
                returnAs type: DataType.Type = DataType.self
            ) throws -> DataType {
                try withUnsafeTemporaryAllocation(
                    byteCount: MemoryLayout<DataType>.size,
                    alignment: MemoryLayout<DataType>.alignment
                ) { buffer in
                    buffer.initializeMemory(as: UInt8.self, repeating: 0)
                    try self.info(flavor: flavor, bufferPointer: buffer)
                    return buffer.load(as: DataType.self)
                }
            }

            // MARK: - Getters

            /// Information about the dynamic queue.
            public var info: kqueue_dyninfo {
                get throws { try self.info(flavor: .info) }
            }

            /// Extended information about each event in the dynamic queue.
            public var extInfo: [kevent_extinfo] {
                get throws {
                    try BSD.Proc.infoReturningCount(maxCount: Int(PROC_PIDFDKQUEUE_KNOTES_MAX)) {
                        try self.info(flavor: .extInfo, bufferPointer: $0)
                    }
                }
            }
        }
    }

    extension BSD.Proc {
        /// Represents a dynamic queue (workloop) in the process.
        /// - Note: The IDs of the process's dynamic queues can be retrieved using ``dynamicQueues``.
        public func dynamicQueue(_ id: kqueue_id_t) -> BSD.ProcDynamicQueue {
            BSD.ProcDynamicQueue(pid: self.pid, id: id)
        }
    }
#endif  // os(macOS)
