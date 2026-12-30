# Story consumer guide

Add the SwiftPM product `Story` from `Swift-Story` to a target. The library uses the Swift standard library. The example uses Foundation for JSON and corresponds to `readingGuideExample()` in the test suite.

```swift
import Foundation
import Story

let north = try Story(title: "North", message: "Short route", content: "3 km")
let south = try Story(title: "South", message: "Long route", content: "5 km")
let routes = try Story(
    title: "Routes", message: "The routes differ in length.", content: "Distance",
    structure: .contrast, arguments: [north, south], relations: [nil],
    adjuncts: [.init(role: "note", text: "Includes a detour.", target: [2])]
)
let data = try JSONEncoder().encode(routes)
let restored = try JSONDecoder().decode(Story.self, from: data)
let distance = try restored.at([2]).content  // "5 km"
```

## Building a narrative

`title`, `message` and `content` are strings in this first profile. The remaining fields describe composition. Every node has its own `structure`, ordered `arguments`, `relations` and `adjuncts`.

| Structure | Direct arguments | Explanation slots |
| --- | --- | --- |
| `.leaf` | None | None |
| `.contrast` | Exactly two | One shared slot |
| `.support(claim: i)` | At least two, with the claim at position i | One shared slot |

Use `[nil]` to leave a shared explanation blank. A support structure describes the author's reasoning. Verifying a claim belongs to the consumer.

## Addressing occurrences

`at([])` returns the receiver. `at([2, 1])` selects the first argument of its second argument. Equal values may occur at different paths. An adjunct with an omitted target applies to its owner. An explicit target must point to a descendant of that owner.

Paths are valid within a fixed story. Reordering children can change the meaning of a valid path.

## Editing occurrences

Start a `StoryEditor` from the example above. Save the key for any position you need to follow.

```swift
let editor = StoryEditor(restored)
let root = try editor.key(at: [])
let first = try editor.key(at: [1])
let second = try editor.key(at: [2])
let swapped = try editor.replacingArguments(of: root, with: [.existing(second), .existing(first)])
let newPath = swapped.paths[second]  // [1]
let note = swapped.story.adjuncts.first?.target  // [1]
```

Continue with the returned snapshot. Its `paths` maps every surviving key to its current absolute path. Keys are local to an editing history and never enter the encoded story. Starting another editor from the same story creates fresh keys.

Supply the complete new order of one owner's direct arguments. Use `.insert(story)` for a new branch with fresh keys throughout. Omit a branch to remove its keys. A support claim follows its argument. Adjuncts keep their own owner and follow their target, including targets below the edited group.

Unknown or repeated keys, cycles, moves across owners and removal of a claim or surviving note's target throw `StoryEditor.EditError`. Replacing a target with an equal copy still removes it. Invalid shapes throw `Story.ValidationError`. A failed edit leaves the original snapshot intact.

## Reopening a selection

Keep the selected `StoryEditor.Key` while editing. If `editor.paths[key]` disappears, clear the selection. In the [garden example](../Examples/Consumer/Sources/GardenExample/GardenWalk.swift), both walks have an identical bench. After the walks trade places, the East bench moves from `[1, 2]` to `[2, 2]`. The old path still returns an equal bench on the West walk. Inserting a rose before the East bench moves it again to `[2, 3]`. The [reading view](StoryV1Compatibility.md#garden-reading-view) follows both notes, their shared summary and a second appearance of the selected bench.

1. Save the current path from the key map alongside the host's document ID and immutable snapshot revision. Keep these three items outside Story v1. A revision must identify exactly one snapshot within that document, even across restarts and undo.
2. On reopen, compare the saved document ID and revision with the independently loaded snapshot's identity. Only on an exact match, resolve the saved path with `try editor.key(at:)` to obtain a fresh key. On mismatch or an invalid path, leave the selection empty or ask for an explicit new selection. Never search by equal text or fall back to the old path.
3. After successful external import, advance the host revision and clear the old selection. If a patch fails, retain the document, revision, editor keys and selection together.

See the [v1 compatibility checks](StoryV1Compatibility.md) for the tested platforms and commands.

## Persistence and checks

Each encoded node carries `version` 1. Decoding validates every child, just as direct construction validates the parent. Unsupported versions, invalid shapes, out-of-range claim positions and invalid targets throw. The encoded bytes are intended for round trips. Do not rely on JSON key ordering for value identity.

Each decoded story allows up to 64 argument steps from the root (depth zero) and 4,096 occurrences including the root. Equal siblings count separately. Exceeding either bound throws `Story.ValidationError.decodingDepthExceeded` or `.decodingSizeExceeded`. Direct construction and plain Codable encoding remain unrestricted. Call `try story.validateDecodingLimits()` before indexing or saving a large locally constructed tree. Editor changes and [StoryJSON](../Adapters/StoryJSON/) exports check the complete candidate automatically. Check input byte size separately before decoding untrusted data, since a single field may contain a large string.

## Optional JSON exchange

The [StoryJSON guide](../Adapters/StoryJSON/) covers installation, the recursive v1 schema and RFC 6902 patches. Keep the Swift value as the source for authoring. Apply an external patch only to the base revision it was prepared for. The result is a fresh editor snapshot. Keep complete local snapshots for undo and redo when equal occurrences must retain their identities. The [JSON client](../Examples/JSONConsumer/Sources/JSONConsumer/main.swift) demonstrates both operations.

## Check the core package

Run `swift test`, `swift test -c release` and `swift run --package-path Examples/Consumer` from the repository root with Swift 6.2 or later. The standalone client uses only the local package's public product.
