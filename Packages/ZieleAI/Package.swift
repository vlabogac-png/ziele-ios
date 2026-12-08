// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "ZieleAI",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "ZieleAI", targets: ["ZieleAI"])],
    dependencies: [.package(path: "../ZieleCore")],
    targets: [
        .target(name: "ZieleAI", dependencies: ["ZieleCore"]),
        .testTarget(name: "ZieleAIEvalTests", dependencies: ["ZieleAI", "ZieleCore"]),
    ]
)
