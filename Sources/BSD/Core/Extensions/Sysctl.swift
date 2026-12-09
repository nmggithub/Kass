import Darwin.POSIX
import Foundation

extension BSD {
    /// Gets kernel state.
    public static func sysctl<DataType: Copyable>(
        _ mibNameArray: consuming [Int32],
        asArrayOf type: DataType.Type = UInt8.self
    ) throws -> [DataType] {
        // We make an initial call to get the expected size of the buffer.
        var length = size_t()
        try BSD.call(
            Darwin.sysctl(&mibNameArray, UInt32(mibNameArray.count), nil, &length, nil, 0)
        )
        let rawPointer = UnsafeMutableRawPointer.allocate(
            byteCount: Int(length),
            alignment: MemoryLayout<DataType>.alignment
        )
        defer { rawPointer.deallocate() }

        // Now we get the actual data, hoping that the length hasn't changed to be larger.
        let oldLength = length
        try BSD.call(
            Darwin.sysctl(&mibNameArray, UInt32(mibNameArray.count), rawPointer, &length, nil, 0)
        )
        // We simulate a kernel error instead of using `fatalError`, so that this failure state is recoverable.
        guard length <= oldLength else { throw POSIXError(.ERANGE) }
        let count = length / MemoryLayout<DataType>.stride
        let bufferPointer = UnsafeBufferPointer<DataType>(
            start: rawPointer.bindMemory(to: DataType.self, capacity: count), count: count
        )
        return Array(bufferPointer)
    }

    /// Gets kernel state.
    /// - Note: Like reading into a variable in C, this reads into a zeroed buffer the size of `DataType`, so if the
    /// kernel returns fewer bytes, the rest stay zero.
    public static func sysctl<DataType: Copyable>(
        _ mibNameArray: consuming [Int32],
        as type: DataType.Type = DataType.self
    ) throws -> DataType {
        // We know the size we need, so unlike the array version, we don't need to get it from the kernel first.
        var length = MemoryLayout<DataType>.size
        let rawPointer = UnsafeMutableRawPointer.allocate(
            byteCount: length, alignment: MemoryLayout<DataType>.alignment
        )
        defer { rawPointer.deallocate() }
        rawPointer.initializeMemory(as: UInt8.self, repeating: 0, count: length)
        try BSD.call(
            Darwin.sysctl(&mibNameArray, UInt32(mibNameArray.count), rawPointer, &length, nil, 0)
        )
        return rawPointer.load(as: type)
    }

    /// Gets kernel state.
    public static func sysctl<DataType: Copyable>(
        _ mibName: String,
        asArrayOf type: DataType.Type = UInt8.self
    ) throws -> [DataType] {
        return try BSD.sysctl(Self.mib(forName: mibName), asArrayOf: type)
    }

    /// Gets kernel state.
    public static func sysctl<DataType: Copyable>(
        _ mibName: String,
        as type: DataType.Type = DataType.self
    ) throws -> DataType {
        return try BSD.sysctl(Self.mib(forName: mibName), as: type)
    }

    /// Gets the management information base (MIB) for a name.
    public static func mib(forName mibName: String) throws -> [Int32] {
        // MIBs have at most `CTL_MAXNAME` components.
        var mibNameArray = [Int32](repeating: 0, count: Int(CTL_MAXNAME))
        var mibNameArrayLength = mibNameArray.count
        try BSD.call(sysctlnametomib(mibName, &mibNameArray, &mibNameArrayLength))
        return Array(mibNameArray.prefix(mibNameArrayLength))
    }

    /// Sets kernel state.
    public static func sysctl<DataType: Copyable>(
        _ mibNameArray: consuming [Int32],
        setToArray value: consuming [DataType]
    ) throws {
        let valuePointer = UnsafeMutablePointer<DataType>.allocate(capacity: value.count)
        defer { valuePointer.deallocate() }
        for (index, element) in value.enumerated() {
            valuePointer.advanced(by: index).initialize(to: element)
        }
        try BSD.call(
            Darwin.sysctl(
                &mibNameArray, UInt32(mibNameArray.count), nil, nil, valuePointer,
                value.count * MemoryLayout<DataType>.stride
            )
        )
    }

    /// Sets kernel state.
    public static func sysctl<DataType: BitwiseCopyable>(
        _ mibNameArray: [Int32],
        setTo value: DataType
    ) throws {
        try withUnsafeBytes(of: value) { bytes in
            try BSD.sysctl(mibNameArray, setToArray: Array(bytes))
        }
    }

    /// Sets kernel state.
    public static func sysctl<DataType: Copyable>(
        _ mibName: String,
        setToArray value: consuming [DataType]
    ) throws {
        var mibNameArrayLength = size_t()
        try BSD.call(sysctlnametomib(mibName, nil, &mibNameArrayLength))
        var mibNameArray = [Int32](repeating: 0, count: Int(mibNameArrayLength))
        try BSD.call(sysctlnametomib(mibName, &mibNameArray, &mibNameArrayLength))
        try BSD.sysctl(mibNameArray, setToArray: value)
    }

    /// Sets kernel state.
    public static func sysctl<DataType: BitwiseCopyable>(
        _ mibName: String,
        setTo value: DataType
    ) throws {
        try withUnsafeBytes(of: value) { bytes in
            try BSD.sysctl(mibName, setToArray: Array(bytes))
        }
    }
}
