// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AulaF75Control",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "AulaF75Core", targets: ["AulaF75Core"]),
        .executable(name: "AulaF75Control", targets: ["AulaF75Control"])
    ],
    targets: [
        .target(
            name: "AulaF75Core",
            path: "Sources/AulaF75Core",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("CoreFoundation")
            ]
        ),
        .executableTarget(
            name: "AulaF75Control",
            dependencies: ["AulaF75Core"],
            path: "Sources/AulaF75Control",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("IOKit"),
                .linkedFramework("QuartzCore")
            ]
        ),
        .testTarget(
            name: "AulaF75CoreTests",
            dependencies: ["AulaF75Core"],
            path: "Tests/AulaF75CoreTests"
        )
    ]
)
