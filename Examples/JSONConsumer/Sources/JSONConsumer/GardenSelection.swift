import Foundation
import GardenExample
import Story
import StoryJSON

func checkGardenSelection(using codec: StoryJSON) throws {
    var guide = try checkGarden { story in
        let saved = try codec.encode(story)
        let decoded = try codec.decode(saved)
        let legacy = try JSONDecoder().decode(Story.self, from: saved)
        precondition(legacy == decoded)
        return decoded
    }
    let before = guide
    let reading = try before.reading()
    guard let selected = before.selection else { fatalError("Missing garden selection") }

    // Only the final candidate is invalid. No part of the edit may escape staging.
    let invalid = """
    [{"op":"replace","path":"/title","value":"Other"},
     {"op":"add","path":"/adjuncts/-","value":{"role":"note","text":"Missing","target":[3]}}]
    """
    let patch = StoryJSON.Patch(data: Data(invalid.utf8), baseRevision: before.revision)
    do {
        try guide.accept { editor, revision in
            try codec.applying(patch, to: editor, currentRevision: revision)
        }
        fatalError("Accepted a dangling target")
    } catch Story.ValidationError.invalidPath([3]) {
        let after = try guide.reading()
        precondition(guide.hasSameState(as: before) && after == reading)
    }

    // Even an empty patch is an external import. Equal content cannot prove identity.
    let unchanged = try codec.difference(from: before.editor.story, to: before.editor.story,
                                         baseRevision: before.revision)
    try guide.accept { editor, revision in
        try codec.applying(unchanged, to: editor, currentRevision: revision)
    }
    precondition(guide.revision == before.revision + 1 && guide.editor.story == before.editor.story)
    precondition(guide.selection == nil && guide.editor.paths[selected] == nil)
    precondition(before.editor.paths.keys.allSatisfy { guide.editor.paths[$0] == nil })
    let imported = try guide.reading()
    precondition(imported.sourceMap == """
    garden@7
    line 3 -> unresolved
    line 4 -> unresolved
    line 5 -> unresolved + unresolved
    line 6 -> unresolved
    """)
}
