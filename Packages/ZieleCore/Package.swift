// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "ZieleCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "ZieleCore", targets: ["ZieleCore"])],
    targets: [
        .target(name: "ZieleCore"),
        .testTarget(name: "ZieleCoreTests", dependencies: ["ZieleCore"]),
    ]
)
