// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AppleMusicRPC",
    defaultLocalization: "ru",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "AppleMusicRPCCore",
            targets: ["AppleMusicRPCCore"]
        ),
        .executable(
            name: "AppleMusicRPC",
            targets: ["AppleMusicRPCApp"]
        )
    ],
    targets: [
        .target(
            name: "AppleMusicRPCCore",
            path: "Sources/AppleMusicRPCCore"
        ),
        .executableTarget(
            name: "AppleMusicRPCApp",
            dependencies: ["AppleMusicRPCCore"],
            path: "Sources/AppleMusicRPCApp"
        ),
        .testTarget(
            name: "AppleMusicRPCTests",
            dependencies: ["AppleMusicRPCCore"],
            path: "Tests/AppleMusicRPCTests"
        )
    ]
)
