// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Ikna", platforms: [.macOS(.v14)],
    products: [.executable(name: "Ikna", targets: ["Ikna"])],
    targets: [.executableTarget(name: "Ikna"), .testTarget(name: "IknaTests", dependencies: ["Ikna"])]
)
