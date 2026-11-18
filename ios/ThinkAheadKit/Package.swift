// swift-tools-version: 5.9
// ThinkAheadKit: the watch app's chess and progress logic, with no UI, so it can be tested with `swift test` on a Mac
// (or any machine with Swift) without a simulator. The watch app (ios/App/Watch) builds its screens on top of it.
import PackageDescription

let package = Package(
    name: "ThinkAheadKit",
    platforms: [.watchOS(.v10), .iOS(.v15), .macOS(.v13)],
    products: [
        .library(name: "ThinkAheadKit", targets: ["ThinkAheadKit"])
    ],
    targets: [
        .target(name: "ThinkAheadKit"),
        .testTarget(name: "ThinkAheadKitTests", dependencies: ["ThinkAheadKit"])
    ]
)
