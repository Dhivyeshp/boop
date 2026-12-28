import BoopCore
import Darwin
import Foundation

/// Processor, memory and network, read only while someone is looking.
@MainActor
final class SystemUsage: ObservableObject {
    @Published private(set) var processor: Double?
    @Published private(set) var memory = 0.0
    @Published private(set) var down = "0 KB/s"
    @Published private(set) var up = "0 KB/s"

    private var ticks: ProcessorTicks?
    private var bytes: (down: UInt64, up: UInt64, at: Date)?
    private var timer: Timer?

    func setWatching(_ on: Bool) {
        guard on != (timer != nil) else { return }
        timer?.invalidate()
        timer = nil
        guard on else {
            (ticks, bytes) = (nil, nil)
            return
        }
        read()
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in Task { @MainActor in self?.read() } }
        timer.tolerance = 0.3
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func read() {
        if let now = Self.readTicks() {
            if let ticks, let load = now.load(since: ticks) { processor = load }
            ticks = now
        }
        if let used = Self.readMemory() { memory = used }
        let now = Self.readBytes(), date = Date()
        if let bytes {
            let time = date.timeIntervalSince(bytes.at)
            down = Transfer.rate(from: bytes.down, to: now.down, over: time)
            up = Transfer.rate(from: bytes.up, to: now.up, over: time)
        }
        bytes = (now.down, now.up, date)
    }

    private static func readTicks() -> ProcessorTicks? {
        var info = host_cpu_load_info(), count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count) }
        }
        guard result == KERN_SUCCESS else { return nil }
        let (user, system, idle, nice) = info.cpu_ticks
        return ProcessorTicks(busy: UInt64(user) + UInt64(system) + UInt64(nice), idle: UInt64(idle))
    }

    /// The share of memory in use, counted the way Activity Monitor does.
    private static func readMemory() -> Double? {
        var info = vm_statistics64(), count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count) }
        }
        guard result == KERN_SUCCESS else { return nil }
        let app = UInt64(info.internal_page_count) - min(UInt64(info.purgeable_count), UInt64(info.internal_page_count))
        let pages = app + UInt64(info.wire_count) + UInt64(info.compressor_page_count)
        return min(Double(pages * UInt64(vm_kernel_page_size)) / Double(ProcessInfo.processInfo.physicalMemory), 1)
    }

    /// Everything that went through the network ports since the Mac started.
    private static func readBytes() -> (down: UInt64, up: UInt64) {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { return (0, 0) }
        defer { freeifaddrs(first) }
        var down: UInt64 = 0, up: UInt64 = 0, next = first
        while let port = next?.pointee {
            next = port.ifa_next
            guard let address = port.ifa_addr, address.pointee.sa_family == UInt8(AF_LINK), let data = port.ifa_data,
                  String(cString: port.ifa_name).hasPrefix("en") else { continue } // leaves out loopback, and tunnels counted twice
            let counts = data.assumingMemoryBound(to: if_data.self).pointee
            down += UInt64(counts.ifi_ibytes)
            up += UInt64(counts.ifi_obytes)
        }
        return (down, up)
    }

    #if DEBUG
    func setSample() { (processor, memory, down, up) = (0.18, 0.62, "1.2 MB/s", "84 KB/s") }
    #endif
}
