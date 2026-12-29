# StoryJSON

Use this optional SwiftPM package to exchange immutable `Story` snapshots as strict JSON. The root package remains independent of Swift-JSON. This package uses the public `JSON`, `JSONSchema` and `JSONPatch` products of [Swift-JSON 2.2.0](https://github.com/ThorFuchs/Swift-JSON/tree/1423940e2651737b601f52d991e07546a9546650).

## Add the package

Use a local Swift-Story checkout. SwiftPM resolves the nested adapter from its directory. A single remote dependency on the repository root exposes only `Story`. With a sibling checkout, add the following dependencies to your manifest and the two products to your target.

```swift
// Package dependencies
.package(path: "../Swift-Story"),
.package(path: "../Swift-Story/Adapters/StoryJSON"),

// Target dependencies
.product(name: "Story", package: "Swift-Story"),
.product(name: "StoryJSON", package: "StoryJSON"),
```

See the [standalone consumer](../../Examples/JSONConsumer/) for a complete manifest and executable.

## Exchange snapshots

```swift
import Foundation
import Story
import StoryJSON

let codec = try StoryJSON()
let sample = try Story(title: "Reading", message: "Steady", content: "4 cm")
let bytes = try codec.encode(sample)
let editor = StoryEditor(try codec.decode(bytes))
let revised = try Story(title: "Reading", message: "Steady", content: "5 cm")
let change = try codec.difference(from: editor.story, to: revised, baseRevision: 7)

// Deliver the revision alongside the RFC 6902 bytes.
let incoming = StoryJSON.Patch(data: change.data, baseRevision: change.baseRevision)
let updated = try codec.applying(incoming, to: editor, currentRevision: 7)
```

- Reuse the codec across operations. It compiles the bundled [Draft 2020-12 schema](Sources/StoryJSON/story-v1.schema.json) offline. `codec.schema` exposes the declaration. `value(for:)` and `decode(_:)` also work directly with Swift-JSON values.
- The strict parser rejects duplicate keys. The closed schema rejects unknown members, wrong versions, invalid shapes and incorrect slot counts. The existing Story decoder checks claims against actual child counts and follows each target relative to its owner. A missing or null target means the owner. Encoding omits a nil target and preserves null relation slots.
- The adapter enforces 64 Story steps and 4,096 occurrences including the root. Its finite Swift-JSON limits use the balanced profile with 136 container levels and 136 pointer tokens to accommodate arrays, nested objects and patch wrappers. Operational failures propagate separately from `StoryJSON.Failure.invalidShape` and `Story.ValidationError`.
- Story paths are one-based. RFC 6902 paths use zero-based JSON Pointer indices. Story path `[2, 1]` maps to `/arguments/1/arguments/0`. Diff inputs are the codec's encodings of the Swift snapshots. Unicode scalar differences survive even when Swift string equality considers the strings equivalent.

## Revision and identity

The host associates each patch with a document and its base revision. It owns the revision counter. Compare and commit in one serialized operation, advancing the revision on every successful edit, import, undo or redo. Never reuse a revision after undo. `applying` rejects a stale revision before parsing and stages all operations privately. Removing the root, a failed operation or a final candidate that fails validation throws and leaves the original editor intact.

A successful external patch creates a new editor with fresh occurrence keys, even for an empty patch. Swapping equal leaves can produce no JSON difference. Use `StoryEditor.replacingArguments` for local edits that preserve references and keep whole editor snapshots for undo and redo. Host-local identities and revisions stay outside the v1 document.

## Run locally

From the repository root, with Swift 6.2 or newer, run the adapter tests and standalone client separately.

```sh
swift test --package-path Adapters/StoryJSON
swift test --package-path Adapters/StoryJSON -c release
swift run --package-path Examples/JSONConsumer
swift run --package-path Examples/JSONConsumer -c release
```

For offline resolution, configure a SwiftPM mirror for each package **before** the commands above. Point it at a local Git clone with tag `2.2.0` at commit `1423940e2651737b601f52d991e07546a9546650`. The two committed lockfiles record that revision.

```sh
for package in Adapters/StoryJSON Examples/JSONConsumer; do
    swift package --package-path "$package" config set-mirror \
        --original https://github.com/ThorFuchs/Swift-JSON.git \
        --mirror file:///path/to/Swift-JSON.git
done
```
