import Foundation
import IOKit

struct ProcessUsage: Identifiable {
    var id: pid_t { pid }
    let pid: pid_t
    let name: String
    let cpuPercent: Double
    let gpuPercent: Double?
    let memoryUsedGB: Double
}

enum ProcessSampler {
    private static var previousGPUTimeByPid: [pid_t: UInt64] = [:]
    private static var previousGPUSampleTime: CFAbsoluteTime?

    internal static func debugLog(_ message: String) {
        let line = "[\(Date())] \(message)\n"
        let path = "/tmp/statiskun-debug.log"
        guard let handle = FileHandle(forWritingAtPath: path) else {
            FileManager.default.createFile(atPath: path, contents: line.data(using: .utf8))
            return
        }
        defer { handle.closeFile() }
        handle.seekToEndOfFile()
        handle.write(line.data(using: .utf8)!)
    }

    static func topProcesses(limit: Int) -> [ProcessUsage] {
        debugLog("topProcesses start")
        let records = sampleProcessesFromPS()
        debugLog("ps records: \(records.count)")
        let gpuUsage = sampleGPUUsage()
        debugLog("gpu usage entries: \(gpuUsage.count)")
        var merged: [pid_t: ProcessUsage] = [:]
        for record in records {
            merged[record.pid] = ProcessUsage(
                pid: record.pid,
                name: record.name,
                cpuPercent: record.cpuPercent,
                gpuPercent: gpuUsage[record.pid],
                memoryUsedGB: record.memoryUsedGB
            )
        }
        return Array(merged.values)
    }

    private struct PSRecord {
        let pid: pid_t
        let name: String
        let cpuPercent: Double
        let memoryUsedGB: Double
    }

    private static func sampleProcessesFromPS() -> [PSRecord] {
        let task = Process()
        task.launchPath = "/bin/ps"
        task.arguments = ["-Aceo", "pid,%cpu,%mem,rss,command"]
        let pipe = Pipe()
        task.standardOutput = pipe
        do {
            try task.run()
        } catch {
            return []
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        guard let output = String(data: data, encoding: .utf8) else { return [] }
        var records: [PSRecord] = []
        for line in output.dropFirst().split(separator: "\n") {
            let fields = line.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
            guard fields.count >= 5, let pid = pid_t(fields[0]), let cpu = Double(fields[1]) else { continue }
            let name = fields[4...].joined(separator: " ").components(separatedBy: "/").last ?? fields[4]
            let rssBytes = (Double(fields[3]) ?? 0) * 1024
            // RSS には Metal（GPU）で確保したメモリが入らないため、アクティビティモニタと同じ
            // phys_footprint を優先する。取得できない（他ユーザーのプロセス）ときだけ RSS。
            let bytes = physFootprint(pid: pid).map { Double($0) } ?? rssBytes
            records.append(PSRecord(pid: pid, name: name, cpuPercent: cpu, memoryUsedGB: bytes / 1024 / 1024 / 1024))
        }
        return records
    }

    private static func physFootprint(pid: pid_t) -> UInt64? {
        var info = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { rebound in
                proc_pid_rusage(pid, RUSAGE_INFO_V4, rebound)
            }
        }
        return result == 0 ? info.ri_phys_footprint : nil
    }

    private static func sampleGPUUsage() -> [pid_t: Double] {
        var iterator: io_iterator_t = IO_OBJECT_NULL
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == kIOReturnSuccess else { return [:] }
        defer { IOObjectRelease(iterator) }
        var current: [pid_t: UInt64] = [:]
        while true {
            let service = IOIteratorNext(iterator)
            if service == IO_OBJECT_NULL { break }
            defer { IOObjectRelease(service) }
            var children: io_iterator_t = IO_OBJECT_NULL
            guard IORegistryEntryGetChildIterator(service, kIOServicePlane, &children) == kIOReturnSuccess else { continue }
            while true {
                let child = IOIteratorNext(children)
                if child == IO_OBJECT_NULL { break }
                defer { IOObjectRelease(child) }
                var properties: Unmanaged<CFMutableDictionary>?
                guard IORegistryEntryCreateCFProperties(child, &properties, kCFAllocatorDefault, 0) == kIOReturnSuccess else { continue }
                let props = properties?.takeRetainedValue() as? [String: Any]
                guard let creator = props?["IOUserClientCreator"] as? String, creator.hasPrefix("pid "),
                      let queues = props?["AppUsage"] as? [[String: Any]] else { continue }
                let parts = creator.dropFirst(4).split(separator: ",", maxSplits: 1)
                guard let first = parts.first, let pid = pid_t(first.trimmingCharacters(in: .whitespaces)), pid > 0 else { continue }
                let total = queues.compactMap { ($0["accumulatedGPUTime"] as? NSNumber)?.uint64Value }.reduce(0, +)
                current[pid, default: 0] += total
            }
        }
        let now = CFAbsoluteTimeGetCurrent()
        let elapsed = previousGPUSampleTime.map { now - $0 }
        previousGPUSampleTime = now
        var usage: [pid_t: Double] = [:]
        if let elapsed, elapsed > 0 {
            for (pid, time) in current {
                let previous = previousGPUTimeByPid[pid] ?? 0
                let delta = Double(time &- previous) / 1_000_000_000
                usage[pid] = min(delta / elapsed * 100, 100)
            }
        }
        previousGPUTimeByPid = current
        return usage
    }
}
