import AppKit
import SwiftUI
import ServiceManagement
import OSLog
import KunUpdateKit
import KunAppKit

private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "jp.mtkg.statskun", category: "App")

@MainActor
final class StatsKunApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var samplerTimer: Timer?
    private var gpuSamplerTimer: Timer?
    private var latestMetrics = SystemMetrics(cpuUsage: 0, gpuUsage: nil, memoryUsage: 0, memoryUsedGB: 0, memoryTotalGB: 0)
    private let updateService = UpdateService()
    private let selfUpdater = SelfUpdater(appName: "StatsKun")
    private var updateCheckTimer: Timer?
    private var availableRelease: ReleaseInfo?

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
            MainActor.assumeIsolated {
                self?.refreshMetrics(nil)
            }
        }
        gpuSamplerTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            _ = ProcessSampler.topProcesses(limit: 0)
        }
        _ = ProcessSampler.topProcesses(limit: 0)
        refreshMetrics(nil)
        startUpdateCheck(interactive: false)
        startUpdateTimer()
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
        if let release = availableRelease {
            menu.addItem(NSMenuItem(title: "Update to \(release.tagName)…", action: #selector(installAvailableUpdate(_:)), keyEquivalent: ""))
        }
        menu.addItem(NSMenuItem(title: "Check for Updates", action: #selector(checkForUpdates(_:)), keyEquivalent: ""))
        addInfoItem("Version \(UpdateService.currentVersion)")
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
        startUpdateCheck(interactive: true)
    }

    @objc private func installAvailableUpdate(_ sender: Any?) {
        guard let release = availableRelease else { return }
        promptInstall(release)
    }

    // MARK: - Update

    /// 定期チェック（間隔は kunkit の共通値）。`Timer` はスリープ中に発火しないため復帰時にもチェックする。
    private func startUpdateTimer() {
        let timer = Timer.scheduledTimer(withTimeInterval: KunUpdateSchedule.checkInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.startUpdateCheck(interactive: false)
            }
        }
        timer.tolerance = KunUpdateSchedule.checkIntervalTolerance
        updateCheckTimer = timer

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(systemDidWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }

    @objc private func systemDidWake() {
        startUpdateCheck(interactive: false)
    }

    private func startUpdateCheck(interactive: Bool) {
        Task { @MainActor in
            do {
                let release = try await updateService.fetchLatestRelease()
                let isNewer = VersionComparator.isNewer(tag: release.tagName, than: UpdateService.currentVersion)
                availableRelease = isNewer ? release : nil
                if interactive {
                    if isNewer {
                        promptInstall(release)
                    } else {
                        showInfo("StatsKun \(UpdateService.currentVersion) is the latest version.")
                    }
                }
            } catch {
                log.error("update check failed: \(error.localizedDescription, privacy: .public)")
                if interactive {
                    showError("Failed to check for updates: \(error.localizedDescription)")
                }
            }
        }
    }

    private func promptInstall(_ release: ReleaseInfo) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "StatsKun \(release.tagName) is available"
        alert.informativeText = "You are currently using \(UpdateService.currentVersion)."
        alert.addButton(withTitle: "Update")
        alert.addButton(withTitle: "Open Release Page")
        alert.addButton(withTitle: "Cancel")
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            performUpdate(release)
        case .alertSecondButtonReturn:
            if let url = URL(string: release.htmlUrl) { NSWorkspace.shared.open(url) }
        default:
            break
        }
    }

    private func performUpdate(_ release: ReleaseInfo) {
        Task { @MainActor in
            do {
                try await selfUpdater.performUpdate(to: release)
            } catch {
                log.error("self-update failed: \(error.localizedDescription, privacy: .public)")
                showError("Failed to update: \(error.localizedDescription)")
            }
        }
    }

    private func showInfo(_ text: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "StatsKun"
        alert.informativeText = text
        alert.runModal()
    }

    private func showError(_ text: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Error"
        alert.informativeText = text
        alert.runModal()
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

MainActor.assumeIsolated {
    StatsKunApp.run()
}
