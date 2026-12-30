import GardenExample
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
precondition(restored == routes && distance == "5 km")

let editor = StoryEditor(restored)
let root = try editor.key(at: [])
let first = try editor.key(at: [1])
let second = try editor.key(at: [2])
let swapped = try editor.replacingArguments(of: root, with: [.existing(second), .existing(first)])
precondition(swapped.paths[second] == [1])
precondition(swapped.story.adjuncts.first?.target == [1])
do {
    _ = try editor.replacingArguments(of: root, with: [.existing(first), .existing(first)])
    fatalError("Expected duplicate rejection")
} catch StoryEditor.EditError.repeatedKey {
    precondition(editor.story == restored && editor.paths[second] == [2])
}

// A Codable round trip preserves the tree, but starts a fresh editor history.
let snapshot = try JSONEncoder().encode(swapped.story)
let reopened = StoryEditor(try JSONDecoder().decode(Story.self, from: snapshot))
precondition(reopened.story == swapped.story && reopened.paths[second] == nil)
do {
    _ = try reopened.replacingArguments(of: root, with: [])
    fatalError("Accepted a key from the previous editor")
} catch StoryEditor.EditError.unknownKey {}

_ = try checkGarden { story in
    try JSONDecoder().decode(Story.self, from: JSONEncoder().encode(story))
}
