import Foundation
import Story
import StoryJSON

let codec = try StoryJSON()
let sample = try Story(title: "Reading", message: "Steady", content: "4 cm")
let pair = try Story(
    title: "Pair", message: "", content: "", structure: .support(claim: 1),
    arguments: [sample, sample], relations: [nil],
    adjuncts: [.init(role: "note", text: "Second", target: [2])]
)
let source = try Story(
    title: "Overview", message: "", content: "", structure: .contrast,
    arguments: [pair, pair], relations: ["Height"],
    adjuncts: [.init(role: "note", text: "Selected", target: [2, 2])]
)
let loaded = try codec.decode(JSONEncoder().encode(source))
let saved = try codec.encode(loaded)
let legacy = try JSONDecoder().decode(Story.self, from: saved)
precondition(legacy == source)

let original = StoryEditor(loaded)
let owner = try original.key(at: [2])
let claim = try original.key(at: [2, 1])
let noted = try original.key(at: [2, 2])
let moved = try original.replacingArguments(of: owner, with: [.existing(noted), .existing(claim)])
precondition(moved.story.arguments[1].structure == .support(claim: 2))
precondition(moved.story.arguments[1].adjuncts[0].target == [1])
precondition(moved.story.adjuncts[0].target == [2, 1])

// Keep complete editor snapshots for undo and redo. Revisions belong to the host.
let history = [original, moved]
for index in [1, 0, 1] {
    precondition(history[index].paths[noted] == [2, index == 0 ? 2 : 1])
    precondition(history[index].paths[claim] == [2, index == 0 ? 1 : 2])
}

let change = try codec.difference(from: loaded, to: moved.story, baseRevision: 7)
let received = StoryJSON.Patch(data: change.data, baseRevision: change.baseRevision)
let imported = try codec.applying(received, to: original, currentRevision: 7)
precondition(imported.story == moved.story && imported.paths[noted] == nil)
do {
    _ = try codec.applying(received, to: imported, currentRevision: 8)
    fatalError("Replayed a stale change")
} catch StoryJSON.Failure.staleRevision {
    precondition(imported.story == moved.story)
}

try checkGardenSelection(using: codec)
