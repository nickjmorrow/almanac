// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "AlmanacKit",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "AlmanacKit", targets: ["AlmanacKit"])],
    targets: [
        .target(
            name: "AlmanacKit",
            resources: [
                .copy("Tarot/Resources/Cards"),
                .copy("Tarot/Resources/cards.json"),
            ]
        ),
        .testTarget(name: "AlmanacKitTests", dependencies: ["AlmanacKit"]),
    ]
)
