import Story
import Testing

private func samples() throws -> Story {
    let item = try Story(title: "Reading", message: "Steady", content: "4 cm")
    let pair = try Story(
        title: "Pair", message: "", content: "", structure: .contrast,
        arguments: [item, item], relations: ["Height"],
        adjuncts: [.init(role: "note", text: "Second", target: [2])]
    )
    return try Story(
        title: "Samples", message: "", content: "", structure: .support(claim: 2),
        arguments: [pair, pair], relations: [nil],
        adjuncts: [.init(role: "note", text: "Local"),
                   .init(role: "note", text: "Selected reading", target: [1, 2])]
    )
}

private func checkIndex(_ editor: StoryEditor) throws {
    var pending: [[Int]] = [[]]
    var count = 0
    while let path = pending.popLast() {
        let node = try editor.story.at(path)
        let key = try editor.key(at: path)
        #expect(editor.paths[key] == path)
        count += 1
        for offset in node.arguments.indices { pending.append(path + [offset + 1]) }
    }
    #expect(editor.paths.count == count)
}

@Test func swapEqualBranchesAndNestedLeaves() throws {
    let original = StoryEditor(try samples())
    let root = try original.key(at: [])
    let pair = try original.key(at: [1])
    let claim = try original.key(at: [2])
    let first = try original.key(at: [1, 1])
    let second = try original.key(at: [1, 2])
    #expect(first != second)
    let moved = try original.replacingArguments(of: root, with: [.existing(claim), .existing(pair)])
    #expect(moved.story.structure == .support(claim: 1))
    #expect(moved.story.adjuncts.last?.target == [2, 2])
    #expect(moved.paths[second] == [2, 2])

    let swapped = try moved.replacingArguments(of: pair, with: [.existing(second), .existing(first)])
    try checkIndex(swapped)
    #expect(swapped.paths[root] == [])
    #expect(swapped.paths[claim] == [1])
    #expect(swapped.paths[first] == [2, 2])
    #expect(swapped.paths[second] == [2, 1])
    #expect(swapped.story.structure == .support(claim: 1))
    #expect(swapped.story.adjuncts.first?.target == nil)
    #expect(swapped.story.adjuncts.last?.target == [2, 1])
    #expect(try swapped.story.at([2]).adjuncts.first?.target == [1])
    #expect(try swapped.story.at([2]).relations == ["Height"])
    #expect(try swapped.story.at([1]) == original.story.at([2]))
    #expect(original.paths[second] == [1, 2])
}

@Test func insertionAllocatesFreshKeysAndRemovalRetiresThem() throws {
    let editor = StoryEditor(try samples())
    let root = try editor.key(at: [])
    let pair = try editor.key(at: [1])
    let claim = try editor.key(at: [2])
    let added = try editor.replacingArguments(of: root, with: [
        .insert(editor.story.at([1])), .existing(pair), .existing(claim)
    ])
    try checkIndex(added)
    let inserted = try added.key(at: [1])
    let leaf = try added.key(at: [1, 2])
    #expect(editor.paths[inserted] == nil)
    #expect(editor.paths[leaf] == nil)
    #expect(added.story.structure == .support(claim: 3))
    #expect(added.story.adjuncts.last?.target == [2, 2])
    let removed = try added.replacingArguments(of: root, with: [.existing(pair), .existing(claim)])
    #expect(removed.paths == editor.paths)
    #expect(removed.story == editor.story)
    #expect(throws: StoryEditor.EditError.unknownKey) {
        try removed.replacingArguments(of: inserted, with: [])
    }
}

@Test func invalidEditsPreserveSource() throws {
    let source = try samples()
    let editor = StoryEditor(source)
    let paths = editor.paths
    let root = try editor.key(at: [])
    let pair = try editor.key(at: [1])
    let claim = try editor.key(at: [2])
    let leaf = try editor.key(at: [1, 1])
    let foreign = try StoryEditor(source).key(at: [1])
    let copy = try source.at([1])
    let cases: [(StoryEditor.Key, [StoryEditor.Argument], StoryEditor.EditError)] = [
        (root, [.existing(pair), .existing(claim), .existing(pair)], .repeatedKey),
        (root, [.existing(root)], .cycle),
        (pair, [.existing(root), .existing(leaf)], .cycle),
        (pair, [.existing(leaf), .existing(claim)], .outsideOwner),
        (root, [.existing(leaf), .existing(claim)], .outsideOwner),
        (root, [.existing(foreign), .existing(claim)], .unknownKey),
        (root, [.existing(pair), .insert(copy)], .removedClaim),
        (root, [.insert(copy), .existing(claim)], .danglingTarget),
        (pair, [.existing(leaf), .insert(copy)], .danglingTarget)
    ]
    for (owner, order, error) in cases {
        #expect(throws: error) { try editor.replacingArguments(of: owner, with: order) }
    }
    #expect(throws: Story.ValidationError.invalidArity) {
        try editor.replacingArguments(of: leaf, with: [.insert(copy)])
    }
    #expect(throws: Story.ValidationError.invalidPath([0])) { try editor.key(at: [0]) }
    #expect(editor.story == source)
    #expect(editor.paths == paths)
}

@Test func ancestorNoteProtectsNestedSupportArgument() throws {
    let item = try Story(title: "Reading", message: "Steady", content: "4 cm")
    let group = try Story(title: "Samples", message: "", content: "", structure: .support(claim: 1),
                          arguments: [item, item, item], relations: [nil])
    let source = try Story(
        title: "Overview", message: "", content: "", structure: .contrast,
        arguments: [item, group], relations: [nil],
        adjuncts: [.init(role: "note", text: "Second sample", target: [2, 2])]
    )
    let editor = StoryEditor(source)
    let owner = try editor.key(at: [2])
    let claim = try editor.key(at: [2, 1])
    let second = try editor.key(at: [2, 2])
    let third = try editor.key(at: [2, 3])
    // The old path would still resolve after deletion, but to the wrong sample.
    #expect(throws: StoryEditor.EditError.danglingTarget) {
        try editor.replacingArguments(of: owner, with: [.existing(claim), .existing(third)])
    }
    #expect(editor.story == source)
    let edited = try editor.replacingArguments(of: owner, with: [.existing(second), .existing(claim)])
    #expect(try edited.story.at([2]).structure == .support(claim: 2))
    #expect(edited.story.adjuncts.first?.target == [2, 1])
    #expect(edited.paths[second] == [2, 1])
    #expect(edited.paths[third] == nil)
}
