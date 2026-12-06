import Foundation
import IOKit

enum GPUBridge {
    static func gpuUsagePercent() -> NSNumber? {
        var iterator: io_iterator_t = IO_OBJECT_NULL
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == kIOReturnSuccess else { return nil }
        defer { IOObjectRelease(iterator) }
        var service = IOIteratorNext(iterator)
        while service != IO_OBJECT_NULL {
            defer { IOObjectRelease(service) }
            var properties: Unmanaged<CFMutableDictionary>?
            guard IORegistryEntryCreateCFProperties(service, &properties, kCFAllocatorDefault, 0) == kIOReturnSuccess else { continue }
            let resolvedProperties = properties?.takeRetainedValue() as? [String: Any]
            guard let stats = resolvedProperties?["PerformanceStatistics"] as? [String: Any] else { continue }
            if let utilization = stats["Device Utilization %"] as? NSNumber ?? stats["GPU Activity(%)"] as? NSNumber {
                return utilization
            }
            service = IOIteratorNext(iterator)
        }
        return nil
    }
}
