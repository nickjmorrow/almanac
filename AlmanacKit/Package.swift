// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "AlmanacKit",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "AlmanacKit", targets: ["AlmanacKit"])],
    dependencies: [.package(url: "https://github.com/nickjmorrow/shared-ui", from: "0.5.19")],
    targets: [
        .target(
            name: "AlmanacKit",
            dependencies: [.product(name: "SharedUI", package: "shared-ui")],
            resources: [
                .copy("Tarot/Resources/Cards"),
                .copy("Tarot/Resources/cards.json"),
            ]
        ),
        .testTarget(name: "AlmanacKitTests", dependencies: ["AlmanacKit"]),
    ]
)
