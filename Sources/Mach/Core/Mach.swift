import Darwin.Mach
import Foundation
import KassHelpers

/// The Mach kernel.
public struct Mach: KassHelpers.Namespace {
    /// Executes a function that returns a Mach error code and throw an error if it fails.
    // This honestly may not need to be `@autoclosure`, as it immediately evaluates the call, but it's been
    //  this way since the beginning, so let's keep it that way for now. Additionally, if we were to remove
    //  the `@autoclosure`, the semantics would change and make "call" not really make sense as a name, and
    //  we don't really want to have to change the name of this function. It is succinct and it matches the
    //  the name of the similar kernel-calling function in BSDCore.
    public static func call(_ call: @autoclosure () -> kern_return_t) throws {
        let kr = call()
        guard kr == KERN_SUCCESS else {
            guard let typedCode = MachError.Code(rawValue: kr) else {
                // Let's try again with an `NSError`. We use `NSMachErrorDomain` because this is still a Mach error (we hope).
                throw NSError(domain: NSMachErrorDomain, code: Int(kr))
            }
            throw MachError(typedCode)
        }
    }
}

extension Mach {
    /// A function that executes a kernel call that expects an array pointer and a desired count, passing an array pointer and count.
    public typealias CountInOutCallBlock<ArrayElement: BitwiseCopyable> = (
        UnsafeMutablePointer<ArrayElement>, inout mach_msg_type_number_t
    ) -> kern_return_t

    /// Executes a kernel call that expects an array pointer and a desired count and returns the result.
    public static func callWithCountInOut<ArrayElement: BitwiseCopyable>(
        count: inout mach_msg_type_number_t, _ call: CountInOutCallBlock<ArrayElement>
    ) throws -> [ArrayElement] {
        let array = UnsafeMutablePointer<ArrayElement>.allocate(capacity: Int(count))
        defer { array.deallocate() }
        try Mach.call(call(array, &count))
        return Array(UnsafeBufferPointer(start: array, count: Int(count)))
    }

    /// Executes a kernel call that expects an array pointer and a desired count and returns the result.
    public static func callWithCountInOut<ArrayElement: BitwiseCopyable, DataType: BitwiseCopyable>(
        type: DataType.Type, _ call: CountInOutCallBlock<ArrayElement>
    ) throws -> DataType {
        var count = mach_msg_type_number_t(
            MemoryLayout<DataType>.size / MemoryLayout<ArrayElement>.size
        )
        // Like a C caller's zeroed struct: the kernel may fill fewer elements than requested (for example, the
        // newest revision of a versioned flavor that it knows about), and the rest of the value stays zero.
        let buffer = UnsafeMutableRawPointer.allocate(
            byteCount: MemoryLayout<DataType>.size, alignment: MemoryLayout<DataType>.alignment
        )
        defer { buffer.deallocate() }
        buffer.initializeMemory(as: UInt8.self, repeating: 0, count: MemoryLayout<DataType>.size)
        try Mach.call(call(buffer.bindMemory(to: ArrayElement.self, capacity: Int(count)), &count))
        return buffer.load(as: DataType.self)
    }

    /// A function that executes a kernel call expecting an array of a specified type, passing an array pointer and count.
    public typealias CountInCallBlock<ArrayElement: BitwiseCopyable> = (
        UnsafeMutablePointer<ArrayElement>, mach_msg_type_number_t
    ) -> kern_return_t

    /// Executes a kernel call with an array of a specified type.
    public static func callWithCountIn<ArrayElement: BitwiseCopyable>(
        array: [ArrayElement], _ call: CountInCallBlock<ArrayElement>
    ) throws {
        try array.withUnsafeBufferPointer { buffer in
            // The kernel calls take a mutable pointer, but they only read the array (MIG copies it into the request
            // message), so the array's own storage can be passed without copying it.
            guard let baseAddress = buffer.baseAddress else {
                // An empty array may not have storage, but the calls still need a valid pointer.
                let placeholder = UnsafeMutablePointer<ArrayElement>.allocate(capacity: 1)
                defer { placeholder.deallocate() }
                return try Mach.call(call(placeholder, 0))
            }
            try Mach.call(
                call(
                    UnsafeMutablePointer(mutating: baseAddress),
                    mach_msg_type_number_t(buffer.count))
            )
        }
    }

    /// Executes a kernel call with a value expressed as an array of a specified type.
    public static func callWithCountIn<ArrayElement: BitwiseCopyable, DataType: BitwiseCopyable>(
        value: DataType, _ call: CountInCallBlock<ArrayElement>
    ) throws {
        let count = mach_msg_type_number_t(
            MemoryLayout<DataType>.size / MemoryLayout<ArrayElement>.size
        )
        // The kernel calls take a mutable pointer, so we need a mutable copy of the value to point to. It's only a
        // stack copy of the value itself (there's no heap allocation), and the kernel only reads it.
        var value = value
        try withUnsafeMutablePointer(to: &value) { valuePointer in
            try valuePointer.withMemoryRebound(to: ArrayElement.self, capacity: Int(count)) {
                try Mach.call(call($0, count))
            }
        }
    }

    /// A function that executes a kernel call that returns an array of a specified type, passing an array pointer and count.
    public typealias CountOutCallBlock<ArrayElement: BitwiseCopyable> = (
        UnsafeMutablePointer<ArrayElement>?, inout mach_msg_type_number_t
    ) -> kern_return_t

    /// Executes a kernel call that returns an array of a specified type.
    public static func callWithCountOut<ArrayElement: BitwiseCopyable>(
        element: ArrayElement.Type, _ call: CountOutCallBlock<ArrayElement>
    ) throws -> [ArrayElement] {
        var count = mach_msg_type_number_t(0)
        try Mach.call(call(nil, &count))
        let array = UnsafeMutablePointer<ArrayElement>.allocate(capacity: Int(count))
        defer { array.deallocate() }
        try Mach.call(call(array, &count))
        return Array(UnsafeBufferPointer(start: array, count: Int(count)))
    }

    /// Executes a kernel call that returns an array of a specified type.
    public static func callWithCountOut<ArrayElement: BitwiseCopyable, DataType: BitwiseCopyable>(
        type: DataType.Type, _ call: CountOutCallBlock<ArrayElement>
    ) throws -> DataType {
        let array = try Mach.callWithCountOut(element: ArrayElement.self, call)
        return array.withUnsafeBytes { arrayBytes in
            arrayBytes.load(as: DataType.self)
        }
    }
}

extension Mach {
    /// Deallocates an array that the kernel returned out-of-line.
    /// - Note: Arrays returned out-of-line by MIG calls (such as `task_threads`) are allocated in the calling task,
    /// and the caller is responsible for deallocating them.
    public static func deallocateOutOfLineArray<Element>(
        _ array: UnsafeMutablePointer<Element>?, count: mach_msg_type_number_t
    ) throws {
        guard let array else { return }
        try Mach.Task.current.vm.deallocate(
            array, size: mach_vm_size_t(Int(count) * MemoryLayout<Element>.stride)
        )
    }
}
