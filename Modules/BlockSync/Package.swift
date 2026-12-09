// swift-tools-version:6.0
import PackageDescription

// Pure Swift sync logic for the Lexical editor: the flat page model, the diff that turns
// edits into block operations, and the merge of remote changes. No UIKit or Services,
// so `swift test` runs it on the Mac in seconds.
let package = Package(
    name: "BlockSync",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "BlockSync", targets: ["BlockSync"]),
    ],
    targets: [
        .target(name: "BlockSync"),
        .testTarget(name: "BlockSyncTests", dependencies: ["BlockSync"]),
    ]
)
