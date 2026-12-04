# MapLayersKit

The generic map and layer code BetterMaps draws its saved places with, as a Swift package
inside this repo (`MapLayersKit/`). BetterMaps builds and behaves exactly as it did before the
code moved; the point is that a second app can draw the same pins, clusters and tag filter
without copying files.

## What it holds

- **Models** — the value snapshots the map draws from (`LayerLite`, `PlaceLite`, `LayerKind`),
  the tag filter math (`TagMatch`, `PlaceFilter`, `MatchedPlace`, `LayerMath`), `MapStyleOption`,
  `WaypointGraph`, and `MapPlace` / `MapLayer`, two protocols another app conforms its own
  models to (BetterMaps does not use them; its SwiftData bridges are in
  `BetterMaps/Models/LayerMath+SwiftData.swift`).
- **Store** — `MapContentStore` (debounced viewport culling and far-zoom clustering, with
  `GeoBox`, `TrailLite`, `ClusterLite`, `CullOutput`) and `TagFilter` (the persisted selection).
- **Views** — `PlaceAnnotationView` and `AnnotationSize`, `ClusterBubble`, `PlacesLayerContent`,
  `TrailsLayerContent`, `DroppedPinAnnotation`, `SearchPin`.
- **Utilities** — `Color(hex:)`, the layer palette and symbols, `DirectionsCamera`.

## The rule: it stays generic

No SwiftData, no transit, no Dublin data, no resources, no dependencies. If a type needs a
`@Model`, a transit type or a bundled file, it belongs in the app. Everything another module
uses must be `public`, and a public struct needs an explicit `public init`. The moved code is
tested where it always was, in `BetterMaps-Tests/`, through the app.

## Why a local package with two manifests

- `MapLayersKit/Package.swift` is the one BetterMaps uses, by path (`packages:` in
  `project.yml`). `BetterMaps/App/MapLayersKitExport.swift` re-exports it, so no app or test
  file imports it by name. The folder is not under `Packages/` because `.gitignore` ignores that.
- `Package.swift` at the repo root describes the same single target (path
  `MapLayersKit/Sources/MapLayersKit`). SwiftPM only reads a manifest at a repo's root, so this
  is what lets another repo depend on this one by git URL. Keep the two manifests in step.

## Using it from another app

- By URL: `.package(url: "<this repo's git URL>", branch: "main")`, then the product
  `MapLayersKit`. In XcodeGen: `packages: { MapLayersKit: { url: ..., branch: main } }` and
  `dependencies: [- package: MapLayersKit]`.
- Then: build `[PlaceLite]` and `[LayerLite]` (directly, or from `MapPlace` / `MapLayer`
  models), call `MapContentStore.update(places:layers:trails:)`, set `store.region`,
  `store.mapSize` and `store.filter`, and draw `PlacesLayerContent` from `store.output` in your
  own `Map`. iOS 17 and Mac Catalyst 17; there is no native macOS target (it uses UIKit).
