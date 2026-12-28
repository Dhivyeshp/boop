import Foundation

/// How busy the processor was between two readings of its counters.
public struct ProcessorTicks: Equatable, Sendable {
    public let busy: UInt64
    public let idle: UInt64

    public init(busy: UInt64, idle: UInt64) { (self.busy, self.idle) = (busy, idle) }

    /// From 0 to 1. Nil if nothing was counted, or the counters started over.
    public func load(since before: ProcessorTicks) -> Double? {
        guard busy >= before.busy, idle >= before.idle else { return nil }
        let used = Double(busy - before.busy), all = used + Double(idle - before.idle)
        return all > 0 ? used / all : nil
    }
}

public enum Transfer {
    /// "1.2 MB/s" from two readings of a byte counter.
    public static func rate(from before: UInt64, to now: UInt64, over seconds: TimeInterval) -> String {
        guard seconds > 0, now >= before else { return "0 KB/s" }
        let speed = Double(now - before) / seconds
        if speed < 999_500 { return "\(Int((speed / 1000).rounded())) KB/s" }
        return String(format: "%.1f MB/s", speed / 1_000_000)
    }
}
