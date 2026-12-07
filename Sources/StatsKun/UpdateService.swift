import Foundation
import KunUpdateKit

/// 公開 GitHub API（api.github.com）へアクセスし、最新リリースを取得する。
/// HTTP 取得は kunkit の `GitHubReleaseFetcher`、zip ダウンロードは kunkit の `SelfUpdater` が担う。
struct UpdateService {
    static let repoFullName = "m-tkg/StatsKun"
    private static let userAgent = "StatsKun"

    enum ServiceError: LocalizedError {
        case decodeFailed

        var errorDescription: String? { "Failed to parse the release information." }
    }

    /// 現在のアプリバージョン（CFBundleShortVersionString）。
    static var currentVersion: String { ReleaseInfo.currentAppVersion }

    /// 最新リリース情報を取得する（ETag 条件付き取得のため 304 はレート制限を消費しない）。
    func fetchLatestRelease() async throws -> ReleaseInfo {
        let fetcher = GitHubReleaseFetcher(repoFullName: Self.repoFullName, userAgent: Self.userAgent)
        let data = try await fetcher.fetchLatestReleaseData()
        guard let release = try? JSONDecoder().decode(ReleaseInfo.self, from: data) else {
            throw ServiceError.decodeFailed
        }
        return release
    }
}
