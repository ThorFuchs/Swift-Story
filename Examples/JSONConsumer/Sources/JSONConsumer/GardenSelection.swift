import Foundation
import Story
import StoryJSON

// Host metadata only. A document revision names exactly one immutable snapshot.
private struct Bookmark {
    let document: String
    let revision: UInt64
    let path: [Int]
}

private struct Guide {
    let document: String
    var revision: UInt64
    var editor: StoryEditor
    var selection: StoryEditor.Key?

    func bookmark() -> Bookmark? {
        guard let selection, let path = editor.paths[selection] else { return nil }
        return Bookmark(document: document, revision: revision, path: path)
    }

    func resolve(_ bookmark: Bookmark) throws -> StoryEditor.Key? {
        guard bookmark.document == document, bookmark.revision == revision else { return nil }
        return try editor.key(at: bookmark.path)
    }

    mutating func accept(_ patch: StoryJSON.Patch, using codec: StoryJSON) throws {
        let next = try codec.applying(patch, to: editor, currentRevision: revision)
        self = Guide(document: document, revision: revision + 1, editor: next)
    }
}

func checkGardenSelection(using codec: StoryJSON) throws {
    let bench = try Story(title: "Bench", message: "Rest here", content: "Shaded")
    func path(_ name: String, past landmark: String) throws -> Story {
        let stop = try Story(title: landmark, message: "First stop", content: "")
        return try Story(title: name, message: "Garden walk", content: "",
                         structure: .contrast, arguments: [stop, bench], relations: [nil])
    }
    let garden = try Story(
        title: "Garden", message: "Choose a walk", content: "", structure: .contrast,
        arguments: [path("East", past: "Pond"), path("West", past: "Oaks")], relations: [nil]
    )
    let original = StoryEditor(garden)
    let east = try original.key(at: [1])
    let west = try original.key(at: [2])
    let selected = try original.key(at: [1, 2])
    let other = try original.key(at: [2, 2])
    let first = Guide(document: "garden", revision: 1, editor: original, selection: selected)
    guard let old = first.bookmark() else { fatalError("Missing initial selection") }

    let moved = try original.replacingArguments(
        of: original.key(at: []), with: [.existing(west), .existing(east)]
    )
    let second = Guide(document: first.document, revision: 2, editor: moved, selection: selected)
    guard let saved = second.bookmark() else { fatalError("Lost selection on reorder") }
    // The old path still resolves to an equal bench, now on the other walk.
    let wrong = try moved.story.at(old.path)
    precondition(wrong == bench && moved.paths[other] == old.path)
    precondition(saved.path == [2, 2] && moved.paths[selected] == saved.path)

    // Load the snapshot identity from the host independently of the bookmark.
    let snapshot = (document: second.document, revision: second.revision, data: try codec.encode(moved.story))
    let opened = StoryEditor(try codec.decode(snapshot.data))
    var guide = Guide(document: snapshot.document, revision: snapshot.revision, editor: opened)
    precondition(opened.paths[selected] == nil && opened.paths[other] == nil)
    let foreign = Bookmark(document: "another-garden", revision: saved.revision, path: saved.path)
    let staleKey = try guide.resolve(old)
    let foreignKey = try guide.resolve(foreign)
    precondition(staleKey == nil && foreignKey == nil)
    guard let rebound = try guide.resolve(saved) else { fatalError("Expected the saved snapshot") }
    guide.selection = rebound
    precondition(opened.paths[rebound] == [2, 2] && opened.story.arguments[1].title == "East")

    // The first operation succeeds in staging. The final candidate has a dangling note.
    let invalid = """
    [{"op":"replace","path":"/title","value":"Other"},
     {"op":"add","path":"/adjuncts/-","value":{"role":"note","text":"Missing","target":[3]}}]
    """
    do {
        try guide.accept(.init(data: Data(invalid.utf8), baseRevision: 2), using: codec)
        fatalError("Accepted a dangling target")
    } catch Story.ValidationError.invalidPath([3]) {
        precondition(guide.editor.story == opened.story && guide.editor.paths == opened.paths)
        precondition(guide.revision == 2 && guide.selection == rebound)
    }

    let reset = try codec.difference(from: opened.story, to: garden, baseRevision: 2)
    try guide.accept(reset, using: codec)
    precondition(guide.revision == 3 && guide.editor.story == garden)
    precondition(guide.selection == nil && guide.editor.paths[rebound] == nil)
    let obsolete = try guide.resolve(saved)
    precondition(obsolete == nil)
}
