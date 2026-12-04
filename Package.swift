// swift-tools-version: 6.0

// This root manifest exists only so OTHER repos can depend on this (public)
// repo by git URL and get MapLayersKit:
//
//     .package(url: "<this repo's git URL>", branch: "main")
//     .product(name: "MapLayersKit", package: "<repo name>")
//
// BetterMaps itself does not use it: the app depends on the package by path,
// through MapLayersKit/Package.swift (see project.yml). Both manifests
// describe the same single target, with no tests and no resources; keep them
// in step. This is not a manifest for the app, which is built from the
// XcodeGen project. See docs/MAPLAYERSKIT.md.

import PackageDescription

let package = Package(
    name: "MapLayersKit",
    // No .macOS: the code uses UIKit (`Color.toHex`), so the Mac is Catalyst.
    platforms: [.iOS(.v17), .macCatalyst(.v17)],
    products: [
        .library(name: "MapLayersKit", targets: ["MapLayersKit"]),
    ],
    targets: [
        .target(name: "MapLayersKit", path: "MapLayersKit/Sources/MapLayersKit"),
    ],
    swiftLanguageModes: [.v6]
)
