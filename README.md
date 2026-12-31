# Swift Story

A small Swift value for writing a narrative once and reading it in different ways. A story carries a title, message, content, structure, ordered arguments, relation slots and local adjuncts.

```swift
import Story

let walk = try Story(title: "Walk", message: "Shorter", content: "3 km")
let ride = try Story(title: "Ride", message: "Longer", content: "5 km")
let routes = try Story(title: "Routes", message: "Compare distances", content: "km",
                       structure: .contrast, arguments: [walk, ride], relations: [nil])
let second = try routes.at([2])
```

The path `[2]` identifies an occurrence in this fixed value. Use [`StoryEditor`](Documentation/AgentDeveloperKit.md#editing-occurrences) to keep track of individual occurrences across edits, even when their values are equal.

For strict JSON import, schema validation and revision-checked JSON Patch exchange, add the [optional StoryJSON package](Adapters/StoryJSON/). The root package has no external dependencies.

## Try it

With Swift 6.2 or later, run `swift test` and `swift test -c release`. The package exports `Story` and uses the Swift standard library. The initial format supports leaves, binary contrast and support with a selected claim. Text is plain Unicode. Presentation, persistence identities and evidence decisions belong to consumers.

[Consumer guide](Documentation/AgentDeveloperKit.md) · [First milestone](Documentation/Session-01.md)

[Recursive stories and v1 migration](Documentation/RecursiveStory.md)

[Garden handoffs and reproducible checks](Documentation/GardenHandoffs.md)

[Story v3 questions, answers and migration](Documentation/StoryV3.md)
