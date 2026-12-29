import Foundation
import JSON
import Story
import StoryJSON
import Testing

// Sorted v1 fixtures, independent of both encoders.
private let leaf = #"{"adjuncts":[],"arguments":[],"content":"4 cm","message":"Steady","relations":[],"structure":{"leaf":{}},"title":"Reading","version":1}"#
private let pair = """
{"adjuncts":[{"role":"note","target":[2],"text":"Second"}],"arguments":[\(leaf),\(leaf)],\
"content":"","message":"","relations":[null],"structure":{"support":{"claim":1}},"title":"Pair","version":1}
"""
private let overview = """
{"adjuncts":[{"role":"note","target":[2,2],"text":"Selected"}],"arguments":[\(pair),\(pair)],\
"content":"","message":"","relations":["Height"],"structure":{"contrast":{}},"title":"Overview","version":1}
"""

@Test func v1ExchangeMatchesBothEncoders() throws {
    let codec = try StoryJSON()
    #expect(codec.schema["properties"]?["arguments"]?["items"]?["$ref"] == "#")
    for fixture in [leaf, pair, overview] {
        let data = Data(fixture.utf8)
        let story = try JSONDecoder().decode(Story.self, from: data)
        #expect(try codec.decode(data) == story)
        #expect(try codec.encode(story) == data)
        #expect(try codec.decode(codec.value(for: story)) == story)
        #expect(try codec.decode(JSONEncoder().encode(story)) == story)
    }
    let local = pair.replacingOccurrences(of: "[2]", with: "null")
    let decoded = try codec.decode(Data(local.utf8))
    #expect(decoded.adjuncts.first?.target == nil)
    #expect(try codec.value(for: decoded)["adjuncts"]?[0]?["target"] == nil)
}

@Test func rejectsMalformedAndUnknownFieldsAtEveryLevel() throws {
    let codec = try StoryJSON()
    for data in ["", "{", #"{"version":1,"version":1}"#] {
        #expect(throws: JSONFailure.self) { try codec.decode(Data(data.utf8)) }
    }
    for (field, replacement) in [
        (#""title":"Reading""#, #""title":"Reading","extra":true"#),
        (#""title":"Reading""#, #""title":false"#),
        (#""version":1"#, #""version":2"#),
        (#""leaf":{}"#, #""contrast":{}"#),
        (#""leaf":{}"#, #""leaf":{},"support":{"claim":1}"#),
        (#""target":[2]"#, #""target":[]"#),
        (#""claim":1"#, #""claim":0"#),
        (#""relations":[null]"#, #""relations":[]"#)
    ] {
        let data = Data(overview.replacingOccurrences(of: field, with: replacement).utf8)
        #expect(throws: StoryJSON.Failure.invalidShape) { try codec.decode(data) }
    }
    let badClaim = pair.replacingOccurrences(of: #""claim":1"#, with: #""claim":3"#)
    let badNote = overview.replacingOccurrences(of: "[2,2]", with: "[2,3]")
    #expect(throws: Story.ValidationError.invalidClaim(3)) { try codec.decode(Data(badClaim.utf8)) }
    #expect(throws: Story.ValidationError.invalidPath([2, 3])) { try codec.decode(Data(badNote.utf8)) }
}

@Test func changesPreserveUnicodeScalarsAndNullableSlots() throws {
    let codec = try StoryJSON()
    let a = try Story(title: "Café", message: "", content: "")
    let b = try Story(title: "Cafe\u{301}", message: "", content: "")
    #expect(a == b)
    let change = try codec.difference(from: a, to: b, baseRevision: 7)
    #expect(try JSON.parse(change.data)[0]?["path"] == "/title")
    let edited = try codec.applying(change, to: StoryEditor(a), currentRevision: 7)
    #expect(edited.story.title.utf8.elementsEqual(b.title.utf8))
    let restored = try codec.decode(codec.encode(edited.story))
    #expect(restored.title.utf8.elementsEqual(b.title.utf8))

    let group = try codec.decode(Data(pair.utf8))
    for (old, new) in [(group, a), (a, group)] {
        let delta = try codec.difference(from: old, to: new, baseRevision: 8)
        let next = try codec.applying(delta, to: StoryEditor(old), currentRevision: 8)
        #expect(next.story == new)
    }
}

@Test func patchFailuresLeaveTheOriginalEditorIntact() throws {
    let codec = try StoryJSON()
    let source = try codec.decode(Data(pair.utf8))
    let editor = StoryEditor(source)
    let originalKeys = editor.paths
    func apply(_ patch: String, revision: UInt64 = 3) throws -> StoryEditor {
        try codec.applying(.init(data: Data(patch.utf8), baseRevision: revision),
                           to: editor, currentRevision: 3)
    }
    #expect(throws: StoryJSON.Failure.staleRevision) { try apply("malformed", revision: 2) }
    #expect(throws: StoryJSON.Failure.removedRoot) { try apply(#"[{"op":"remove","path":""}]"#) }
    #expect(throws: JSONFailure.self) {
        try apply(#"[{"op":"replace","path":"/title","value":"Other"},{"op":"test","path":"/title","value":"Pair"}]"#)
    }
    #expect(throws: StoryJSON.Failure.invalidShape) {
        try apply(#"[{"op":"add","path":"/arguments/0/extra","value":true}]"#)
    }
    #expect(throws: Story.ValidationError.invalidClaim(3)) {
        try apply(#"[{"op":"replace","path":"/title","value":"Other"},{"op":"replace","path":"/structure/support/claim","value":3}]"#)
    }
    #expect(throws: Story.ValidationError.invalidPath([3])) {
        try apply(#"[{"op":"replace","path":"/adjuncts/0/target","value":[3]}]"#)
    }
    let changed = try apply(#"[{"op":"remove","path":"/title"},{"op":"add","path":"/title","value":"Updated"}]"#)
    #expect(changed.story.title == "Updated")
    #expect(changed.paths.keys.allSatisfy { originalKeys[$0] == nil })
    #expect(editor.story == source)
    #expect(editor.paths == originalKeys)
}

@Test func equalValueMoveIsNotAnEditorCommand() throws {
    let codec = try StoryJSON()
    let editor = StoryEditor(try codec.decode(Data(overview.utf8)))
    let raw = #"[{"op":"move","from":"/arguments/1/arguments/0","path":"/arguments/1/arguments/1"}]"#
    let imported = try codec.applying(.init(data: Data(raw.utf8), baseRevision: 1), to: editor, currentRevision: 1)
    let diff = try codec.difference(from: editor.story, to: imported.story, baseRevision: 1)
    #expect(diff.data == Data("[]".utf8))
    #expect(imported.paths.keys.allSatisfy { editor.paths[$0] == nil })
}

private func support(_ arguments: [Story]) throws -> Story {
    try Story(title: "", message: "", content: "", structure: .support(claim: 1),
              arguments: arguments, relations: [nil])
}

@Test func deepestV1LeafSurvivesExchangeAndPatch() throws {
    let codec = try StoryJSON()
    let item = try Story(title: "", message: "", content: "4 cm")
    var before = item
    var after = try Story(title: "", message: "", content: "5 cm")
    for _ in 0..<64 {
        before = try support([before, item])
        after = try support([after, item])
    }
    let bytes = try codec.encode(before)
    let editor = StoryEditor(try codec.decode(bytes))
    let diff = try codec.difference(from: before, to: after, baseRevision: 42)
    let next = try codec.applying(diff, to: editor, currentRevision: 42)
    #expect(try next.story.at(Array(repeating: 1, count: 64)).content == "5 cm")

    let tooDeep = try support([before, item])
    let malformed = try JSONEncoder().encode(tooDeep)
    #expect(throws: Story.ValidationError.decodingDepthExceeded) { try codec.decode(malformed) }
    #expect(throws: Story.ValidationError.decodingDepthExceeded) { try codec.encode(tooDeep) }
}

@Test func externalAndLocalSizeLimitsAgree() throws {
    let codec = try StoryJSON()
    let item = try Story(title: "", message: "", content: "")
    let full = try support(Array(repeating: item, count: 4095))
    let editor = StoryEditor(try codec.decode(codec.encode(full)))
    let copy = #"[{"op":"copy","from":"/arguments/0","path":"/arguments/-"}]"#
    let patch = StoryJSON.Patch(data: Data(copy.utf8), baseRevision: 1)
    #expect(throws: Story.ValidationError.decodingSizeExceeded) {
        try codec.applying(patch, to: editor, currentRevision: 1)
    }
    #expect(editor.paths.count == 4096)
    let tooMany = try support(full.arguments + [item])
    #expect(throws: Story.ValidationError.decodingSizeExceeded) { try codec.encode(tooMany) }
}
