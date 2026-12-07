// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "StatsKun",
    platforms: [
        .macOS(.v14)
    ],
    dependencies: [
        // 更新チェック（KunUpdateKit）と自己更新（KunAppKit）は他の kun アプリと共通の kunkit を使う。
        .package(url: "https://github.com/m-tkg/kunkit.git", from: "1.3.0")
    ],
    targets: [
        .executableTarget(
            name: "StatsKun",
            dependencies: [
                .product(name: "KunUpdateKit", package: "kunkit"),
                .product(name: "KunAppKit", package: "kunkit"),
            ]
        ),
    ]
)
