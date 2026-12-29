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

Paths are valid within a fixed story. Reordering children can change the meaning of a valid path. An editor should track identities separately and resolve targets again before constructing a new value.

## Persistence and checks

Each encoded node carries `version` 1. Decoding validates every child, just as direct construction validates the parent. Unsupported versions, invalid shapes, out-of-range claim positions and invalid targets throw. The encoded bytes are intended for round trips. Do not rely on JSON key ordering for value identity.

Run `swift test` and `swift test -c release` with Swift 6.2 or later.
