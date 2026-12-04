// swift-tools-version: 6.0

// MapLayersKit: the generic map and layer code BetterMaps draws its saved
// places with. This is the manifest BetterMaps itself uses, by path
// (`packages: MapLayersKit: path: MapLayersKit` in project.yml). The
// Package.swift at the repo root describes the same single target so other
// repos can depend on this one by git URL; keep the two in step.
// See docs/MAPLAYERSKIT.md.

import PackageDescription

let package = Package(
    name: "MapLayersKit",
    // No .macOS: the code uses UIKit (`Color.toHex`), so the Mac is Catalyst.
    platforms: [.iOS(.v17), .macCatalyst(.v17)],
    products: [
        .library(name: "MapLayersKit", targets: ["MapLayersKit"]),
    ],
    targets: [
        .target(name: "MapLayersKit", path: "Sources/MapLayersKit"),
    ],
    swiftLanguageModes: [.v6]
)
