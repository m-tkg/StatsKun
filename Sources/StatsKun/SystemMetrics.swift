import Foundation

struct SystemMetrics {
    var cpuUsage: Double
    var gpuUsage: Double?
    var memoryUsage: Double
    var memoryUsedGB: Double
    var memoryTotalGB: Double
}

enum SystemSampler {
    private static var previousCPUTicks: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?

    static func sample() -> SystemMetrics {
        let cpu = cpuUsage()
        return SystemMetrics(
            cpuUsage: cpu,
            gpuUsage: gpuUsage(),
            memoryUsage: memoryUsage(),
            memoryUsedGB: memoryUsedGB(),
            memoryTotalGB: memoryTotalGB()
        )
    }

    private static func cpuUsage() -> Double {
        var size = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)
        var info = host_cpu_load_info_data_t()
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(size)) { rebound in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, rebound, &size)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }
        let ticks = (user: UInt64(info.cpu_ticks.0), system: UInt64(info.cpu_ticks.1), idle: UInt64(info.cpu_ticks.2), nice: UInt64(info.cpu_ticks.3))
        let previous = previousCPUTicks
        previousCPUTicks = ticks
        guard let previous else { return 0 }
        let userDelta = Double(ticks.user &- previous.user)
        let systemDelta = Double(ticks.system &- previous.system)
        let idleDelta = Double(ticks.idle &- previous.idle)
        let niceDelta = Double(ticks.nice &- previous.nice)
        let total = userDelta + systemDelta + idleDelta + niceDelta
        guard total > 0 else { return 0 }
        return (total - idleDelta) / total * 100
    }

    private static func gpuUsage() -> Double? {
        GPUBridge.gpuUsagePercent()?.doubleValue
    }

    private static func memoryUsage() -> Double {
        let used = memoryUsedGB()
        let total = memoryTotalGB()
        guard total > 0 else { return 0 }
        return used / total * 100
    }

    private static func memoryUsedGB() -> Double {
        var size = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        var info = vm_statistics64_data_t()
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(size)) { rebound in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, rebound, &size)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }
        let pageSize = vm_page_size
        let wired = Int64(info.wire_count) * Int64(pageSize)
        let active = Int64(info.active_count) * Int64(pageSize)
        let compressed = Int64(info.compressor_page_count) * Int64(pageSize)
        let inactive = Int64(info.inactive_count) * Int64(pageSize)
        let free = Int64(info.free_count) * Int64(pageSize)
        _ = free
        let used = wired + active + compressed + inactive
        return Double(used) / 1024 / 1024 / 1024
    }

    private static func memoryTotalGB() -> Double {
        let info = ProcessInfo.processInfo.physicalMemory
        return Double(info) / 1024 / 1024 / 1024
    }
}
