import Foundation

public struct Timing: Sendable {
    public let label: String
    public let nanosecondsPerCall: Double
    public let totalMilliseconds: Double
}

/// Warms up, then times `body` over `iterations`. `body` receives the iteration index so callers can
/// vary their input and stop the optimiser hoisting the call out of the loop.
@discardableResult
public func measure(
    _ label: String,
    iterations: Int = 200_000,
    warmup: Int = 5_000,
    _ body: (Int) -> Int
) -> Timing {
    var sink = 0
    for i in 0 ..< warmup { sink &+= body(i) }

    let start = DispatchTime.now().uptimeNanoseconds
    for i in 0 ..< iterations { sink &+= body(i) }
    let elapsed = DispatchTime.now().uptimeNanoseconds - start

    precondition(sink >= 0, "sink kept the work alive")
    let totalMs = Double(elapsed) / 1_000_000
    return Timing(
        label: label,
        nanosecondsPerCall: Double(elapsed) / Double(iterations),
        totalMilliseconds: totalMs
    )
}

public func report(_ timings: [Timing], baseline: String? = nil) {
    let width = (timings.map(\.label.count).max() ?? 0) + 2
    let baselineTiming = timings.first { $0.label == baseline }
    for timing in timings {
        let padded = timing.label.padding(toLength: width, withPad: " ", startingAt: 0)
        var line = "  \(padded)\(Int(timing.nanosecondsPerCall.rounded())) ns/call"
        if let baselineTiming, timing.label != baseline {
            let ratio = baselineTiming.nanosecondsPerCall / timing.nanosecondsPerCall
            line += "   \((ratio * 10).rounded() / 10)x vs \(baseline!)"
        }
        print(line)
    }
}

/// Deterministic inputs, so runs are comparable.
public enum Inputs {
    public static let doubles: [Double] = (0 ..< 1024).map { 1.0 + Double($0) * 0.37 }
    public static let bytes: [UInt8] = (0 ..< 1024).map { UInt8(truncatingIfNeeded: $0 * 31) }
    /// 64 distinct 64-byte payloads, the shape `Schema`'s `StateVector.hexString()` produces.
    public static let payloads: [[UInt8]] = (0 ..< 64).map { offset in
        (0 ..< 64).map { UInt8(truncatingIfNeeded: $0 * 7 + offset) }
    }
}
