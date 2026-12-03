// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "IdeaMemo",
    platforms: [.macOS(.v14)],
    dependencies: [
        // 設定アプリ風のUI部品（別リポジトリ）
        .package(url: "https://github.com/knk1313/mac-settings-ui", from: "0.1.1")
    ],
    targets: [
        .executableTarget(
            name: "IdeaMemo",
            dependencies: [.product(name: "MacSettingsUI", package: "mac-settings-ui")],
            path: "Sources/IdeaMemo"),
        .testTarget(
            name: "IdeaMemoTests",
            dependencies: ["IdeaMemo"],
            path: "Tests/IdeaMemoTests")
    ]
)
