// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SolarClockKit",
    platforms: [.iOS(.v17), .watchOS(.v10), .macOS(.v13)],
    products: [.library(name: "SolarClockKit", targets: ["SolarClockKit"])],
    targets: [
        .target(name: "SolarClockKit"),
        .testTarget(name: "SolarClockKitTests", dependencies: ["SolarClockKit"])
    ]
)
