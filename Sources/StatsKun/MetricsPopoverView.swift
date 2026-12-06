import SwiftUI

struct MetricsPopoverView: View {
    let metrics: SystemMetrics
    var processes: [ProcessUsage] = []
    var onShowMenu: (() -> Void)?

    private let limit = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MetricRow(title: "CPU", percent: metrics.cpuUsage)
            MetricRow(title: "GPU", percent: metrics.gpuUsage)
            MetricRow(title: "Mem", percent: metrics.memoryUsage, detail: String(format: "%.1f GB / %.1f GB", metrics.memoryUsedGB, metrics.memoryTotalGB))
            Divider()
            ProcessSection(title: "CPU", processes: processes.sorted { $0.cpuPercent > $1.cpuPercent }, format: { String(format: "%.1f%%", $0.cpuPercent) })
            ProcessSection(title: "GPU", processes: processes.sorted { ($0.gpuPercent ?? -1) > ($1.gpuPercent ?? -1) }, format: { $0.gpuPercent.map { String(format: "%.1f%%", $0) } ?? "n/a" })
            ProcessSection(title: "Mem", processes: processes.sorted { $0.memoryUsedGB > $1.memoryUsedGB }, format: { String(format: "%.1f GB", $0.memoryUsedGB) })
            Divider()
            Button("Options") {
                onShowMenu?()
            }
            .font(.system(size: 11))
        }
        .padding()
        .frame(width: 300)
    }
}

private struct MetricRow: View {
    let title: String
    let percent: Double?
    var detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if let percent {
                    Text(String(format: "%.0f%%", percent))
                        .font(.system(size: 11, weight: .semibold))
                } else {
                    Text("n/a")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            if let detail {
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct ProcessSection: View {
    let title: String
    let processes: [ProcessUsage]
    let format: (ProcessUsage) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(title) Top \(min(processes.count, 5))")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
            ForEach(processes.prefix(5)) { process in
                HStack {
                    Text(process.name)
                        .font(.system(size: 11))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Text(format(process))
                        .font(.system(size: 11))
                }
            }
        }
    }
}
