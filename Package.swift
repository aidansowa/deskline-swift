// swift-tools-version:5.9
// Swift packages version by git tag, so there is no version field here.
// Version 0.1.0 is published from https://github.com/aidansowa/deskline-swift
// and indexed by Swift Package Index.
import PackageDescription

let package = Package(
    name: "Deskline",
    platforms: [.macOS(.v12), .iOS(.v15)],
    products: [.library(name: "Deskline", targets: ["Deskline"])],
    targets: [
        .target(name: "Deskline"),
        .testTarget(name: "DesklineTests", dependencies: ["Deskline"]),
    ]
)
