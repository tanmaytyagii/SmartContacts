// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FuzzyPrecision",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(
            name: "FuzzyPrecision",
            dependencies: [.product(name: "SmartContactsCore", package: "SmartContacts")]
        )
    ]
)
