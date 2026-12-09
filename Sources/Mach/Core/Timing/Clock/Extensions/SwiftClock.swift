import Darwin.Mach
import Foundation

/// Adds mathematical helpers for `mach_timespec`.
extension mach_timespec:
    @retroactive Equatable,
    @retroactive AdditiveArithmetic
{
    public static func == (lhs: mach_timespec, rhs: mach_timespec) -> Bool {
        lhs.tv_sec == rhs.tv_sec && lhs.tv_nsec == rhs.tv_nsec
    }

    public static func < (lhs: mach_timespec, rhs: mach_timespec) -> Bool {
        lhs.tv_sec < rhs.tv_sec || (lhs.tv_sec == rhs.tv_sec && lhs.tv_nsec < rhs.tv_nsec)
    }

    public static func - (lhs: mach_timespec, rhs: mach_timespec) -> mach_timespec {
        let (seconds, secondsOverflowed) = lhs.tv_sec.subtractingReportingOverflow(
            rhs.tv_sec
        )
        guard !secondsOverflowed else { fatalError("Overflow!") }
        let nanoseconds = clock_res_t(Int(lhs.tv_nsec) - Int(rhs.tv_nsec))
        return switch true {
        case nanoseconds >= 0: mach_timespec(tv_sec: seconds, tv_nsec: nanoseconds)
        case nanoseconds < 0:
            mach_timespec(
                tv_sec: seconds - 1,
                tv_nsec: nanoseconds + clock_res_t(NSEC_PER_SEC)
            )
        default: fatalError("Unreachable!")
        }
    }

    public static func + (lhs: mach_timespec, rhs: mach_timespec) -> mach_timespec {
        let (seconds, secondsOverflowed) = lhs.tv_sec.addingReportingOverflow(
            rhs.tv_sec
        )
        guard !secondsOverflowed else { fatalError("Overflow!") }
        let nanoseconds = Int(lhs.tv_nsec) + Int(rhs.tv_nsec)
        let overflowedSeconds = UInt64(nanoseconds) / NSEC_PER_SEC
        let actualSeconds = UInt64(seconds) + overflowedSeconds
        guard actualSeconds <= UInt64(UInt32.max) else { fatalError("Overflow!") }
        let actualNanoseconds = UInt64(nanoseconds) % NSEC_PER_SEC
        guard actualNanoseconds <= UInt64(clock_res_t.max) else { fatalError("Overflow!") }
        return mach_timespec(
            tv_sec: UInt32(actualSeconds),
            tv_nsec: clock_res_t(actualNanoseconds)
        )
    }

    public static var zero: mach_timespec { .init(tv_sec: 0, tv_nsec: 0) }
}

@available(macOS 13.0, iOS 16.0, *)
extension Mach.Clock: Clock, @unchecked Sendable {
    /// A duration on the clock.
    /// - Note: Mach has no signed duration type (`mach_timespec` can't be negative, and `clock_res_t` only holds
    /// about 2 seconds), so this is Swift's own duration type.
    public typealias Duration = Swift.Duration

    public struct Instant: InstantProtocol, Comparable {

        public let value: mach_timespec

        public init(_ value: mach_timespec) { self.value = value }

        public typealias Duration = Swift.Duration

        /// The instant as a number of nanoseconds.
        private var nanoseconds: Int64 {
            Int64(self.value.tv_sec) * Int64(NSEC_PER_SEC) + Int64(self.value.tv_nsec)
        }

        public static func < (lhs: Mach.Clock.Instant, rhs: Mach.Clock.Instant) -> Bool {
            lhs.value < rhs.value
        }

        public func advanced(by duration: Duration) -> Instant {
            let (seconds, nanoseconds) = (self.nanoseconds + duration.machNanoseconds)
                .quotientAndRemainder(dividingBy: Int64(NSEC_PER_SEC))
            // This traps if the result is before zero or too far in the future for a `mach_timespec`.
            return Instant(
                mach_timespec(tv_sec: UInt32(seconds), tv_nsec: clock_res_t(nanoseconds)))
        }

        public func duration(to other: Self) -> Duration {
            .nanoseconds(other.nanoseconds - self.nanoseconds)
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(self.value.tv_sec)
            hasher.combine(self.value.tv_nsec)
        }
    }

    /// ***Unsafe.*** The current time of the clock.
    /// - Warning: This property will crash the program if the kernel call fails.
    public var now: Instant { try! .init(self.time) }

    /// ***Unsafe.*** The minimum resolution of the clock.
    /// - Warning: This property will crash the program if the kernel call fails.
    /// - Important: This actually returns the current resolution of the clock, as the minimum resolution
    /// attribute is basically deprecated. Given that the resolution cannot change, this should be fine.
    public var minimumResolution: Duration {
        let nanoseconds: clock_res_t = try! self.clockAttributes.get(.resolution)
        return .nanoseconds(Int64(nanoseconds))
    }

    /// ***Unsafe.*** Sleeps until a given time.
    /// - Warning: This function will crash the program if the kernel call fails.
    /// - Important: The `tolerance` parameter is ignored.
    @available(iOS 13.0, *)
    public func sleep(until time: Instant, tolerance: Duration?) async {
        try! self.sleep(until: time.value)
    }
}

@available(macOS 13.0, iOS 16.0, *)
extension Mach.Alarm {
    /// Sets an alarm to ring at a given time.
    public static func allocate(
        name: mach_port_name_t? = nil,
        onClock clock: Mach.Clock, at time: Mach.Clock.Instant
    ) throws -> Self {
        try Self.allocate(name: name, onClock: clock, time: time.value, type: .absolute)
    }

    /// Sets an alarm to ring after a given duration.
    public static func allocate(
        name: mach_port_name_t? = nil,
        onClock clock: Mach.Clock, after duration: Mach.Clock.Duration
    ) throws -> Self {
        // A relative alarm time can't be negative.
        guard duration >= .zero else { throw MachError(.invalidValue) }
        return try Self.allocate(
            name: name, onClock: clock, time: duration.machTimespec, type: .relative
        )
    }
}

@available(macOS 13.0, iOS 16.0, *)
extension Swift.Duration {
    /// The duration as a number of nanoseconds (rounded toward zero).
    fileprivate var machNanoseconds: Int64 {
        let (seconds, attoseconds) = self.components
        return seconds * Int64(NSEC_PER_SEC) + attoseconds / 1_000_000_000
    }
}
