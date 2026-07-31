// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "swift-formatting-benchmarks",
    platforms: [.macOS(.v11)],
    targets: [
        .target(name: "Implementations"),
        .executableTarget(name: "Fidelity", dependencies: ["Implementations"]),
        .executableTarget(name: "Benchmarks", dependencies: ["Implementations"]),
        .executableTarget(name: "Exhaustive", dependencies: ["Implementations"]),
    ]
)
