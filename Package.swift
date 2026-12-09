// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SmartContactsCore",
    platforms: [.iOS(.v18), .macOS(.v14)],
    products: [
        .library(name: "SmartContactsCore", targets: ["SmartContactsCore"])
    ],
    targets: [
        .target(name: "SmartContactsCore"),
        .testTarget(name: "SmartContactsCoreTests", dependencies: ["SmartContactsCore"])
    ]
)
