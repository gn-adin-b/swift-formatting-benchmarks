// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "fe-formatting-benchmarks",
    targets: [
        .target(name: "Implementations"),
        .executableTarget(name: "Fidelity", dependencies: ["Implementations"]),
        .executableTarget(name: "Benchmarks", dependencies: ["Implementations"]),
    ]
)
