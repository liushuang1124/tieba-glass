// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TiebaKit",
    platforms: [.iOS(.v18), .macOS(.v13)],
    products: [
        .library(name: "TiebaKit", targets: ["TiebaKit"])
    ],
    targets: [
        .target(name: "TiebaKit"),
        .testTarget(name: "TiebaKitTests", dependencies: ["TiebaKit"])
    ],
    // 先用 Swift 5 语言模式编译：协议层是纯值类型 + async，不需要严格并发检查来添乱。
    // 想切 Swift 6 模式，把这里改成 [.v6]，再把 App 的 SWIFT_VERSION 改成 6.0 即可。
    swiftLanguageModes: [.v5]
)
