// swift-tools-version:5.9
// Publish-ready Swift Package Index metadata. Not published:
// there is no public package repository or release tag yet, and
// Swift packages version by git tag, so there is no version
// field here. Publishing waits for owner registry accounts and
// approval, per docs/sdk-publish-runbook-v2.md in the repository.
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
