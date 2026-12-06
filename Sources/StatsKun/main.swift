import AppKit
import SwiftUI
import ServiceManagement

final class StatsKunApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var samplerTimer: Timer?
    private var gpuSamplerTimer: Timer?
    private var latestMetrics = SystemMetrics(cpuUsage: 0, gpuUsage: nil, memoryUsage: 0, memoryUsedGB: 0, memoryTotalGB: 0)

    static func run() {
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        let delegate = StatsKunApp()
        application.delegate = delegate
        application.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        updateStatusIcon()

        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        samplerTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            self?.refreshMetrics(nil)
        }
        gpuSamplerTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            _ = ProcessSampler.topProcesses(limit: 0)
        }
        _ = ProcessSampler.topProcesses(limit: 0)
        refreshMetrics(nil)
        SparkleUpdater.start()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        func addInfoItem(_ title: String) {
            let item = NSMenuItem(title: title, action: #selector(noopProcess(_:)), keyEquivalent: "")
            item.target = self
            menu.addItem(item)
        }

        addInfoItem(String(format: "CPU: %.0f%%", latestMetrics.cpuUsage))
        addInfoItem("GPU: \(latestMetrics.gpuUsage.map { String(format: "%.0f%%", $0) } ?? "--%")")
        addInfoItem(String(format: "Mem: %.0f%% (%.1f/%.1f GB)", latestMetrics.memoryUsage, latestMetrics.memoryUsedGB, latestMetrics.memoryTotalGB))

        let processes = ProcessSampler.topProcesses(limit: 5)

        func addSection(_ title: String, sorted processes: [ProcessUsage], detail: (ProcessUsage) -> String) {
            addInfoItem("\(title) Top 5")
            for process in processes.prefix(5) {
                let item = NSMenuItem(title: "  \(process.name)  \(detail(process))", action: #selector(noopProcess(_:)), keyEquivalent: "")
                item.target = self
                menu.addItem(item)
            }
        }

        addSection("CPU", sorted: processes.sorted { $0.cpuPercent > $1.cpuPercent }, detail: { String(format: "%.1f%%", $0.cpuPercent) })
        addSection("GPU", sorted: processes.sorted { ($0.gpuPercent ?? -1) > ($1.gpuPercent ?? -1) }, detail: { $0.gpuPercent.map { String(format: "%.1f%%", $0) } ?? "--" })
        addSection("Mem", sorted: processes.sorted { $0.memoryUsedGB > $1.memoryUsedGB }, detail: { String(format: "%.1f GB", $0.memoryUsedGB) })

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Update Metrics", action: #selector(refreshMetrics(_:)), keyEquivalent: "r"))
        menu.addItem(NSMenuItem(title: "Open StatsKun Website", action: #selector(openWebsite(_:)), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Check for Updates", action: #selector(checkForUpdates(_:)), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin(_:)), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Quit StatsKun", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        menu.items.forEach { item in
            guard item.action != nil, item.action != #selector(NSApplication.terminate(_:)) else { return }
            item.target = self
        }
    }

    @objc private func refreshMetrics(_ sender: Any?) {
        latestMetrics = SystemSampler.sample()
        updateStatusIcon()
    }

    @objc private func noopProcess(_ sender: Any?) {}

    @objc private func openWebsite(_ sender: Any?) {
        NSWorkspace.shared.open(URL(string: "https://github.com/m-tkg/StatsKun")!)
    }

    @objc private func checkForUpdates(_ sender: Any?) {
        SparkleUpdater.checkForUpdates()
    }

    @objc private func toggleLaunchAtLogin(_ sender: Any?) {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSSound.beep()
        }
    }

    private func updateStatusIcon() {
        statusItem.button?.image = MetricsIconRenderer.render(
            cpu: latestMetrics.cpuUsage,
            gpu: latestMetrics.gpuUsage,
            mem: latestMetrics.memoryUsage
        )
        statusItem.button?.image?.isTemplate = false
    }
}

StatsKunApp.run()
