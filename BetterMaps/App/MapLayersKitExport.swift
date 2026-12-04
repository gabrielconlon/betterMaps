// The generic map and layer code (`LayerLite`, `PlaceLite`, `LayerMath`,
// `MapContentStore`, `TagFilter`, the pin views, `Color(hex:)` and so on)
// lives in the local package MapLayersKit. Re-exporting it here makes the
// package's public API visible to every file in the app, and to the tests
// through their `@testable import CustomMapApp`, without editing any of
// them. This is the only import of MapLayersKit in the app; do not add
// `import MapLayersKit` anywhere else. See docs/MAPLAYERSKIT.md.
@_exported import MapLayersKit
