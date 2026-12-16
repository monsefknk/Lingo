// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Lingo",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "lingo", targets: ["lingo"])],
    dependencies: [.package(url: "https://github.com/apple/swift-argument-parser", from: "1.5.0")],
    targets: [
        .target(name: "LingoCore"),
        .executableTarget(name: "lingo", dependencies: ["LingoCore", .product(name: "ArgumentParser", package: "swift-argument-parser")]),
        .testTarget(name: "LingoCoreTests", dependencies: ["LingoCore"]),
    ]
)
