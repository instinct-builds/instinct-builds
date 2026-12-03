// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "FORGEKIT",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "ForgekitCore", targets: ["ForgekitCore"]),
        .executable(name: "forgekit", targets: ["FORGEKITApp"]),
        .executable(name: "forgekit-render", targets: ["forgekit-render"]),
    ],
    targets: [
        .target(name: "ForgekitCore"),
        .target(name: "ForgekitScene", dependencies: ["ForgekitCore"]),
        .executableTarget(
            name: "FORGEKITApp",
            dependencies: ["ForgekitCore", "ForgekitScene"]
        ),
        .executableTarget(
            name: "forgekit-render",
            dependencies: ["ForgekitCore", "ForgekitScene"]
        ),
        .testTarget(
            name: "ForgekitCoreTests",
            dependencies: ["ForgekitCore"]
        ),
    ]
)
