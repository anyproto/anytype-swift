// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Lexical",
    platforms: [
        .iOS(.v17),
    ],
    products: [
        .library(name: "Lexical", targets: ["Lexical"]),
        .library(name: "EditorHistoryPlugin", targets: ["EditorHistoryPlugin"]),
    ],
    targets: [
        // ANYTYPE: optimized even in Debug, so editor timings reflect real use.
        .target(name: "Lexical", path: "Sources/Lexical", swiftSettings: [.swiftLanguageMode(.v5), .unsafeFlags(["-O"])]),
        .target(name: "EditorHistoryPlugin", dependencies: ["Lexical"], path: "Sources/EditorHistoryPlugin", swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
