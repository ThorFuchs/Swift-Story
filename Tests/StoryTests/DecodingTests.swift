import Foundation
import Story
import Testing

// Fixed version 1 bytes, independent of the current encoder.
private let goldenLeaf = #"{"adjuncts":[],"arguments":[],"content":"4 cm","message":"Steady","relations":[],"structure":{"leaf":{}},"title":"Reading","version":1}"#
private let golden = """
{"adjuncts":[{"role":"note","target":[2],"text":"Second"}],"arguments":[\(goldenLeaf),\(goldenLeaf)],\
"content":"","message":"","relations":[null],"structure":{"support":{"claim":2}},"title":"Pair","version":1}
"""

@Test func versionOneGoldenAndDamagedRoots() throws {
    let bytes = Data(golden.utf8)
    let story = try JSONDecoder().decode(Story.self, from: bytes)
    #expect(story.structure == .support(claim: 2))
    #expect(story.adjuncts.first?.target == [2])
    #expect(try story.at([2]).content == "4 cm")
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    #expect(try encoder.encode(story) == bytes)

    let damaged = golden.replacingOccurrences(of: #""target":[2]"#, with: #""target":[0]"#)
    #expect(throws: Story.ValidationError.invalidPath([0])) {
        try JSONDecoder().decode(Story.self, from: Data(damaged.utf8))
    }
    for root in ["null", "[]", "{}", String(golden.dropLast())] {
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(Story.self, from: Data(root.utf8))
        }
    }
}

private func group(_ children: [Story]) throws -> Story {
    try Story(title: "", message: "", content: "", structure: .support(claim: 1),
              arguments: children, relations: [nil])
}

private func roundTrip(_ story: Story) throws -> Story {
    try JSONDecoder().decode(Story.self, from: JSONEncoder().encode(story))
}

@Test func decodingDepthCountsEdgesFromRoot() throws {
    let leaf = try Story(title: "", message: "", content: "")
    var tree = leaf
    for _ in 0..<Story.maximumDecodingDepth { tree = try group([tree, leaf]) }
    let decoded = try roundTrip(tree)
    #expect(try decoded.at(Array(repeating: 1, count: 64)) == leaf)
    let tooDeep = try group([tree, leaf])
    #expect(throws: Story.ValidationError.decodingDepthExceeded) { try roundTrip(tooDeep) }
}

@Test func decodingSizeIncludesRootAndAllBranches() throws {
    let leaf = try Story(title: "", message: "", content: "")
    let limit = Story.maximumDecodingOccurrences
    let branch = try group(Array(repeating: leaf, count: limit - 3))
    let full = try group([branch, leaf])
    #expect(try roundTrip(full).arguments[0].arguments.count == 4093)
    let tooMany = try group([branch, leaf, leaf])
    #expect(throws: Story.ValidationError.decodingSizeExceeded) { try roundTrip(tooMany) }
    let tooWide = try group(Array(repeating: leaf, count: limit))
    #expect(throws: Story.ValidationError.decodingSizeExceeded) { try roundTrip(tooWide) }
}

@Test func localEditsRespectTheWholeTreeBudget() throws {
    let leaf = try Story(title: "", message: "", content: "")
    let editor = StoryEditor(try group([leaf, leaf]))
    let root = try editor.key(at: [])
    let claim = try editor.key(at: [1])
    func inserting(_ branch: Story) throws -> StoryEditor {
        try editor.replacingArguments(of: root, with: [.existing(claim), .insert(branch)])
    }
    var branch = leaf
    for _ in 0..<63 { branch = try group([branch, leaf]) }
    let deep = try inserting(branch)
    #expect(try roundTrip(deep.story) == deep.story)
    let oneDeeper = try group([branch, leaf])
    #expect(throws: Story.ValidationError.decodingDepthExceeded) { try inserting(oneDeeper) }

    let full = try inserting(group(Array(repeating: leaf, count: 4093)))
    #expect(full.paths.count == 4096)
    let tooWide = try group(Array(repeating: leaf, count: 4094))
    #expect(throws: Story.ValidationError.decodingSizeExceeded) { try inserting(tooWide) }
    #expect(editor.paths[claim] == [1])
    #expect(editor.story.arguments == [leaf, leaf])
}
