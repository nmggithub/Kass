#if os(macOS)
    import Darwin.POSIX
    import Foundation
    import KassC.ProcInfoPrivate
    import KassHelpers

    extension BSD {
        /// A flavor of PID info.
        public struct ProcPIDInfoFlavor: KassHelpers.NamedOptionEnum {
            /// The name of the flavor, if it can be determined.
            public var name: String?

            /// Represents a PID info flavor with an optional name.
            public init(name: String?, rawValue: Int32) {
                self.name = name
                self.rawValue = rawValue
            }

            /// The raw value of the flavor.
            public let rawValue: Int32
            public static let allCases: [Self] = [
                // Public flavors
                .listFDs, .taskAllInfo, .bsdInfo, .taskInfo, .threadInfo, .listThreads, .regionInfo,
                .regionPathInfo, .vnodePathInfo, .threadPathInfo, .path, .workQueueInfo,
                .shortBSDInfo, .listFileports, .threadID64Info,
                // Private flavors
                .pidUniqueIdentifier, .bsdInfoWithUniqueIdentifier, .archInfo, .coalitionInfo,
                .noteExit, .regionPathInfo2, .regionPathInfo3, .exitReason, .exitReasonBasic,
                .listDynamicQueues, .listThreadIDs, .vmRealtimeFaultInfo, .platform, .regionPath,
                .ipcTableInfo, .threadSchedulingInfo, .threadCounts, .listUserPointers,
            ]

            // MARK: - Public Flavors

            public static let listFDs = Self(
                name: "listFDs", rawValue: PROC_PIDLISTFDS
            )

            public static let taskAllInfo = Self(
                name: "taskAllInfo", rawValue: PROC_PIDTASKALLINFO
            )

            public static let bsdInfo = Self(
                name: "bsdInfo", rawValue: PROC_PIDTBSDINFO
            )

            public static let taskInfo = Self(
                name: "taskInfo", rawValue: PROC_PIDTASKINFO
            )

            public static let threadInfo = Self(
                name: "threadInfo", rawValue: PROC_PIDTHREADINFO
            )

            public static let listThreads = Self(
                name: "listThreads", rawValue: PROC_PIDLISTTHREADS
            )

            public static let regionInfo = Self(
                name: "regionInfo", rawValue: PROC_PIDREGIONINFO
            )

            public static let regionPathInfo = Self(
                name: "regionPathInfo", rawValue: PROC_PIDREGIONPATHINFO
            )

            public static let vnodePathInfo = Self(
                name: "vnodePathInfo", rawValue: PROC_PIDVNODEPATHINFO
            )

            public static let threadPathInfo = Self(
                name: "threadPathInfo", rawValue: PROC_PIDTHREADPATHINFO
            )

            public static let path = Self(
                name: "path", rawValue: PROC_PIDPATHINFO
            )

            public static let workQueueInfo = Self(
                name: "workQueueInfo", rawValue: PROC_PIDWORKQUEUEINFO
            )

            public static let shortBSDInfo = Self(
                name: "shortBSDInfo", rawValue: PROC_PIDT_SHORTBSDINFO
            )

            public static let listFileports = Self(
                name: "listFileports", rawValue: PROC_PIDLISTFILEPORTS
            )

            public static let threadID64Info = Self(
                name: "threadID64Info", rawValue: PROC_PIDTHREADID64INFO
            )

            // MARK: - Private Flavors

            public static let pidUniqueIdentifier = Self(
                name: "pidUniqueIdentifier", rawValue: PROC_PIDUNIQIDENTIFIERINFO
            )

            public static let bsdInfoWithUniqueIdentifier = Self(
                name: "bsdInfoWithUniqueIdentifier", rawValue: PROC_PIDT_BSDINFOWITHUNIQID
            )

            public static let archInfo = Self(
                name: "archInfo", rawValue: PROC_PIDARCHINFO
            )

            public static let coalitionInfo = Self(
                name: "coalitionInfo", rawValue: PROC_PIDCOALITIONINFO
            )

            public static let noteExit = Self(
                name: "noteExit", rawValue: PROC_PIDNOTEEXIT
            )

            public static let regionPathInfo2 = Self(
                name: "regionPathInfo2", rawValue: PROC_PIDREGIONPATHINFO2
            )

            public static let regionPathInfo3 = Self(
                name: "regionPathInfo3", rawValue: PROC_PIDREGIONPATHINFO3
            )

            public static let exitReason = Self(
                name: "exitReason", rawValue: PROC_PIDEXITREASONINFO
            )

            public static let exitReasonBasic = Self(
                name: "exitReasonBasic", rawValue: PROC_PIDEXITREASONBASICINFO
            )

            public static let listUserPointers = Self(
                name: "listUserPointers", rawValue: PROC_PIDLISTUPTRS
            )

            public static let listDynamicQueues = Self(
                name: "listDynamicQueues", rawValue: PROC_PIDLISTDYNKQUEUES
            )

            public static let listThreadIDs = Self(
                name: "listThreadIDs", rawValue: PROC_PIDLISTTHREADIDS
            )

            public static let vmRealtimeFaultInfo = Self(
                name: "vmRealtimeFaultInfo", rawValue: PROC_PIDVMRTFAULTINFO
            )

            public static let platform = Self(
                name: "platform", rawValue: PROC_PIDPLATFORMINFO
            )

            public static let regionPath = Self(
                name: "regionPath", rawValue: PROC_PIDREGIONPATH
            )

            public static let ipcTableInfo = Self(
                name: "ipcTableInfo", rawValue: PROC_PIDIPCTABLEINFO
            )

            public static let threadSchedulingInfo = Self(
                name: "threadSchedulingInfo", rawValue: PROC_PIDTHREADSCHEDINFO
            )

            public static let threadCounts = Self(
                name: "threadCounts", rawValue: PROC_PIDTHREADCOUNTS
            )
        }

        /// The information about a process.
        public struct Proc {
            /// The PID of the process.
            public let pid: pid_t

            /// Represents a process with a PID.
            public init(pid: pid_t) { self.pid = pid }

            /// Gets information about the process.
            @discardableResult
            public func info(
                flavor: BSD.ProcPIDInfoFlavor,
                arg: UInt64 = 0,
                bufferPointer: UnsafeMutableRawBufferPointer
            ) throws -> Int32 {
                return try BSD.Proc.info(
                    forPID: self.pid, call: .pidInfo,
                    flavor: flavor.rawValue, arg: arg,
                    bufferPointer: bufferPointer
                )
            }

            /// Gets information about the process.
            @discardableResult
            public func info(
                flavor: BSD.ProcPIDInfoFlavor,
                arg: UInt64 = 0,
                buffer: inout Data
            ) throws -> Int32 {
                try buffer.withUnsafeMutableBytes {
                    try self.info(flavor: flavor, arg: arg, bufferPointer: $0)
                }
            }

            /// Gets information about a process and return it as a specific type.
            public func info<DataType>(
                flavor: BSD.ProcPIDInfoFlavor,
                arg: UInt64 = 0,
                returnAs type: DataType.Type = DataType.self
            ) throws -> DataType {
                var buffer = Data(repeating: 0, count: MemoryLayout<DataType>.size)
                try self.info(flavor: flavor, arg: arg, buffer: &buffer)
                return buffer.withUnsafeBytes { $0.load(as: DataType.self) }
            }

            /// Gets information about a process and return it as an array of a specific type.
            public func info<DataType>(
                flavor: BSD.ProcPIDInfoFlavor,
                // We default to 0 to indicate "no value" for flavors that don't use the argument.
                arg: UInt64 = 0,
                returnAsArrayOf type: DataType.Type = DataType.self,
                count: Int
            ) throws -> [DataType] {
                let bufferPointer = UnsafeMutableBufferPointer<DataType>
                    .allocate(capacity: count)
                defer { bufferPointer.deallocate() }
                let rawBufferPointer = UnsafeMutableRawBufferPointer(bufferPointer)
                let returnedBufferSize = try info(
                    flavor: flavor, arg: arg,
                    bufferPointer: rawBufferPointer
                )
                return Array(
                    rawBufferPointer
                        .prefix(Int(returnedBufferSize))
                        .assumingMemoryBound(to: DataType.self)
                )
            }

            // MARK: - Public Flavor Getters

            /// Information about all file descriptors for the process.
            public var fileDescriptors: [proc_fdinfo] {
                get throws {
                    let maxFDsPerProc = try BSD.sysctl("kern.maxfilesperproc")
                        .withUnsafeBytes { $0.load(as: Int32.self) }
                    return try self.info(flavor: .listFDs, count: Int(maxFDsPerProc))
                }
            }

            /// All information about the task for the process.
            public var taskAllInfo: proc_taskallinfo {
                get throws { try self.info(flavor: .taskAllInfo) }
            }

            /// BSD information about the process.
            public var bsdInfo: proc_bsdinfo {
                get throws { try self.info(flavor: .bsdInfo) }
            }

            /// Information about a task for the process.
            public var taskInfo: proc_taskinfo {
                get throws { try self.info(flavor: .taskInfo) }
            }

            /// Gets information about a thread for the process.
            /// - Note: The `tsdAddress` parameter is a pointer to the thread-specific data (TSD) for the thread. These
            /// addresses can be retrieved using ```tsdAddresses```.
            public func threadInfo(tsdAddress: UnsafeRawPointer) throws -> proc_threadinfo {
                let tsdAddressAsUInt64 = UInt64(UInt(bitPattern: tsdAddress))
                return try self.info(flavor: .threadInfo, arg: tsdAddressAsUInt64)
            }

            /// The list of thread-specific data (TSD) addresses for all threads in the process.
            /// - Note: The addresses returned by this function are, more specifically, the values of the pointer
            /// field `cthread_self` for each of the thread structs in the kernel. In practice though, that field
            /// is used by the kernel to store the address of the thread-specific data (TSD).
            public var tsdAddresses: [UnsafeRawPointer] {
                get throws {
                    // The name is a bit vague, but this is the maximum number of threads for a task (and BSD}
                    // processes map onto Mach tasks), so it's also the maximum thread count for processes.
                    let maxThreadsPerProc = try BSD.sysctl("kern.num_taskthreads")
                        .withUnsafeBytes { $0.load(as: Int32.self) }
                    let addresses: [UInt64] = try self.info(
                        flavor: .listThreads,
                        count: Int(maxThreadsPerProc)
                    )
                    return addresses.map { UnsafeRawPointer(bitPattern: Int($0))! }
                }
            }

            /// Gets information about a region in the process.
            public func regionInfo(address: UnsafeRawPointer) throws -> proc_regioninfo {
                try self.info(flavor: .regionInfo, arg: UInt64(UInt(bitPattern: address)))
            }

            /// Gets information about a region in a process, including the path.
            public func regionPathInfo(address: UnsafeRawPointer) throws -> proc_regionwithpathinfo
            {
                try self.info(flavor: .regionPathInfo, arg: UInt64(UInt(bitPattern: address)))
            }

            /// Information about the vnode for the process.
            public var vnodePathInfo: proc_vnodepathinfo {
                get throws { try self.info(flavor: .vnodePathInfo) }
            }

            /// Gets information about a thread in a process, including the path.
            public func threadPathInfo(tsdAddress: UnsafeRawPointer) throws
                -> proc_threadwithpathinfo
            {
                try self.info(flavor: .threadPathInfo, arg: UInt64(UInt(bitPattern: tsdAddress)))
            }

            /// The path of the executable for the process.
            public var path: String? {
                get throws {
                    var pathBuffer = Data(repeating: 0, count: Int(MAXPATHLEN))
                    try self.info(flavor: .path, buffer: &pathBuffer)
                    return pathBuffer.withUnsafeBytes {
                        (bufferPointer) -> String? in
                        guard let stringPointer = bufferPointer.baseAddress
                        else { return nil }
                        return String(
                            cString: stringPointer.bindMemory(
                                to: CChar.self, capacity: pathBuffer.count)
                        )
                    }
                }
            }

            /// Information about the work queues for the process.
            public var workQueueInfo: proc_workqueueinfo {
                get throws { try self.info(flavor: .workQueueInfo) }
            }

            /// Short BSD information about the process.
            public var shortBSDInfo: proc_bsdshortinfo {
                get throws { try self.info(flavor: .shortBSDInfo) }
            }

            /// Information about all file ports for the process.
            public var fileports: [proc_fileportinfo] {
                get throws {
                    // Fileports aren't actually limited by this (the real limit, the port table size, is only exposed
                    // on development kernels), but it's the maximum the kernel generally expects. A process with more
                    // fileports than this gets a truncated list.
                    let maxFileportsPerProc = try BSD.sysctl("kern.maxfilesperproc")
                        .withUnsafeBytes { $0.load(as: Int32.self) }
                    return try self.info(flavor: .listFileports, count: Int(maxFileportsPerProc))
                }
            }

            /// Gets information about a thread in the process.
            /// - Note: The `threadID` parameter is the thread's unique 64-bit ID. These IDs can be retrieved
            /// using ``threadIDs``.
            public func threadInfo(threadID: UInt64) throws -> proc_threadinfo {
                try self.info(flavor: .threadID64Info, arg: threadID)
            }

            // MARK: - Private Flavor Getters

            /// Unique identifier information for the process.
            public var uniqueIdentifier: proc_uniqidentifierinfo {
                get throws {
                    try self.info(flavor: .pidUniqueIdentifier)
                }
            }

            /// BSD information for a process, along with the unique identifier information.
            public var bsdInfoWithUniqueIdentifier: proc_bsdinfowithuniqid
            {
                get throws {
                    try self.info(flavor: .bsdInfoWithUniqueIdentifier)
                }
            }

            /// Gets architecture information for the process.
            public var archInfo: proc_archinfo {
                get throws { try self.info(flavor: .archInfo) }
            }

            /// Gets coalition information for the process.
            public var coalitionInfo: proc_pidcoalitioninfo {
                get throws { try self.info(flavor: .coalitionInfo) }
            }

            /// Gets exit information for the process.
            public var noteExit: UInt32 {
                get throws { try self.info(flavor: .noteExit) }
            }

            /// Gets region information for a process, including the path.
            public func regionPathInfo2(address: UnsafeRawPointer) throws
                -> proc_regionwithpathinfo
            {
                try self.info(flavor: .regionPathInfo2, arg: UInt64(UInt(bitPattern: address)))
            }

            /// Gets region information for a process, including the path.
            public func regionPathInfo3(address: UnsafeRawPointer) throws
                -> proc_regionwithpathinfo
            {
                try self.info(flavor: .regionPathInfo3, arg: UInt64(UInt(bitPattern: address)))
            }

            /// Exit reason information for the process.
            public var exitReason: proc_exitreasoninfo {
                get throws { try self.info(flavor: .exitReason) }
            }

            /// Basic exit reason information for the process.
            public var exitReasonBasic: proc_exitreasonbasicinfo {
                get throws { try self.info(flavor: .exitReasonBasic) }
            }

            /// The list of user pointers for the process.
            public var userPointers: [UnsafeRawPointer?] {
                get throws {
                    // This is `MAX_UPTRS`, which is private to `bsd/kern/proc_info.c` in XNU.
                    let maxUserPointers = 16392
                    let rawPointers: [UInt64] = try BSD.Proc.infoReturningCount(
                        maxCount: maxUserPointers
                    ) { try self.info(flavor: .listUserPointers, bufferPointer: $0) }
                    return rawPointers.map { UnsafeRawPointer(bitPattern: Int($0)) }
                }
            }

            /// The list of dynamic queues for the process.
            public var dynamicQueues: [kqueue_id_t] {
                get throws {
                    try BSD.Proc.infoReturningCount(maxCount: Int(PROC_PIDDYNKQUEUES_MAX)) {
                        try self.info(flavor: .listDynamicQueues, bufferPointer: $0)
                    }
                }
            }

            /// The list of thread IDs for the process.
            public var threadIDs: [UInt64] {
                get throws {  // The name is a bit vague, but this is the maximum number of threads for a task (and BSD
                    // processes map onto Mach tasks), so it's also the maximum thread count for processes.
                    let maxThreadsPerProc = try BSD.sysctl("kern.num_taskthreads")
                        .withUnsafeBytes { $0.load(as: Int32.self) }
                    return try self.info(flavor: .listThreadIDs, count: Int(maxThreadsPerProc))
                }
            }

            /// Fault records for threads in the process that use real-time scheduling.
            /// - Note: The kernel only allows this for the current process.
            /// - Warning: The kernel keeps these records in a system-wide ring buffer, whose size is a `TUNABLE`
            /// (`vmrtf_num_records` in XNU's `osfmk/vm/vm_fault.c`). We assume it has its default size
            /// (`VMRTF_NUM_RECORDS_DEFAULT`), so this may miss records if the `vm_rtfault_records` boot-arg is
            /// set, or if a future kernel changes the default.
            public var vmRealtimeFaultRecords: [vm_rtfault_record_t] {
                get throws {
                    // TODO: Consider reading the actual size from the `vm_rtfault_records` boot-arg.
                    // This is `VMRTF_NUM_RECORDS_DEFAULT`, which Swift can't import.
                    let maxRecords =
                        Int(VMRTF_DEFAULT_BUFSIZE) / MemoryLayout<vm_rtfault_record_t>.size
                    return try BSD.Proc.infoReturningCount(maxCount: maxRecords) {
                        try self.info(flavor: .vmRealtimeFaultInfo, bufferPointer: $0)
                    }
                }
            }

            /// The platform for the process.
            public var platform: UInt32 {
                get throws { try self.info(flavor: .platform) }
            }

            /// The path of a region in the process.
            public func regionPath(address: UnsafeRawPointer) throws -> proc_regionpath {
                try self.info(flavor: .regionPath, arg: UInt64(UInt(bitPattern: address)))
            }

            /// Information about the IPC table for the process.
            public var ipcTableInfo: proc_ipctableinfo {
                get throws { try self.info(flavor: .ipcTableInfo) }
            }

            /// Scheduling information for a thread in the process.
            public var threadSchedulingInfo: proc_threadschedinfo {
                get throws { try self.info(flavor: .threadSchedulingInfo) }
            }

            /// Gets the counters for a thread in the process, one for each performance level it ran on.
            /// - Note: The kernel returns a `proc_threadcounts` header followed by a variable-length array of
            /// `proc_threadcounts_data`, sized by the `hw.nperflevels` sysctl. `ptc_len` is the number of elements in
            /// the array.
            public func threadCounts(forThreadID threadID: UInt64) throws
                -> [proc_threadcounts_data]
            {
                let numberOfPerformanceLevels = try BSD.sysctl("hw.nperflevels")
                    .withUnsafeBytes { $0.load(as: Int32.self) }
                let headerSize = MemoryLayout<proc_threadcounts>.size
                let elementStride = MemoryLayout<proc_threadcounts_data>.stride
                var buffer = Data(
                    repeating: 0, count: headerSize + Int(numberOfPerformanceLevels) * elementStride
                )
                let returnedSize = Int(
                    try self.info(flavor: .threadCounts, arg: threadID, buffer: &buffer)
                )
                return buffer.withUnsafeBytes { bytes in
                    let count = min(
                        Int(bytes.loadUnaligned(as: proc_threadcounts.self).ptc_len),
                        max(returnedSize - headerSize, 0) / elementStride
                    )
                    return (0..<count).map {
                        bytes.loadUnaligned(
                            fromByteOffset: headerSize + $0 * elementStride,
                            as: proc_threadcounts_data.self
                        )
                    }
                }
            }
        }
    }
#endif  // os(macOS)
