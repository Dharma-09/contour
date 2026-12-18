// swift-tools-version:5.9
import PackageDescription

// ContourCore is plain Swift (gesture recognition, settings), so it builds and
// tests on any platform. The app and the multitouch bridge are macOS only.
var targets: [Target] = [
    .target(name: "ContourCore", path: "Sources/ContourCore"),
    .testTarget(name: "ContourCoreTests", dependencies: ["ContourCore"], path: "Tests/ContourCoreTests"),
]

var products: [Product] = [
    .library(name: "ContourCore", targets: ["ContourCore"]),
]

#if os(macOS)
targets += [
    .target(name: "CMultitouch", path: "Sources/CMultitouch"),
    .executableTarget(
        name: "Contour",
        dependencies: ["ContourCore", "CMultitouch"],
        path: "Sources/Contour",
        linkerSettings: [
            .linkedFramework("AppKit"),
            .linkedFramework("ApplicationServices"),
            .linkedFramework("ServiceManagement"),
        ]
    ),
]
products.append(.executable(name: "Contour", targets: ["Contour"]))
#endif

let package = Package(
    name: "Contour",
    platforms: [.macOS(.v13)],
    products: products,
    targets: targets
)
