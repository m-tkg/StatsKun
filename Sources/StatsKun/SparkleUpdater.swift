import Foundation
import Sparkle

enum SparkleUpdater {
    private static var controller: SPUStandardUpdaterController?

    static func start() {
        guard Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil else { return }
        let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        self.controller = controller
    }

    static func checkForUpdates() {
        controller?.checkForUpdates(nil)
    }
}
