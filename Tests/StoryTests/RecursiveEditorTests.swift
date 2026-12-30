import Story
import Testing

private typealias Editor = RecursiveEditor
private typealias Node = RecursiveStory

@Test func typedLookupAndOrder() throws {
    let bed = try Node(message: "Rose")
    let walk = try Node(message: "", structure: .contrast, arguments: [bed, bed],
                        relations: [nil], adjuncts: [.init(role: "note", story: bed)])
    var paths: [StoryPath] = []
    walk.visit { path, _ in paths.append(path) }
    #expect(paths == [[], [.argument(1)], [.argument(2)], [.adjunct(1)]])
    #expect(try walk.at(arguments: [1]) == bed)
    #expect(throws: Node.Failure.absentExplanation(1)) { try walk.at([.relation(1)]) }
    for step: StoryStep in [.argument(0), .argument(3), .relation(0), .relation(2), .adjunct(-1), .adjunct(2)] {
        #expect(throws: Node.Failure.invalidStep(step)) { try walk.at([step]) }
    }
}

@Test func followJointGrounds() throws {
    let bed = try Node(message: "Rose")
    let walk = try Node(message: "", structure: .support(claim: 1), arguments: [bed, bed, bed],
                        relations: [bed], adjuncts: [.init(role: "note", story: bed, target: [.argument(2)])])
    let editor = Editor(walk)
    let owner = try editor.key(at: [])
    let claim = try editor.key(at: [.argument(1)])
    let left = try editor.key(at: [.argument(2)])
    let right = try editor.key(at: [.argument(3)])
    let reason = try editor.key(at: [.relation(1)])
    let order: [Editor.Argument] = [.existing(right), .existing(claim), .existing(left)]
    let swapped = try editor.replacingArguments(of: owner, with: order)
    #expect(swapped.paths[left] == [.argument(3)] && swapped.paths[right] == [.argument(1)])
    #expect(swapped.story.structure == .support(claim: 2))
    #expect(swapped.story.adjuncts[0].target == [.argument(3)])
    #expect(swapped.paths[reason] == [.relation(1)])
    #expect(throws: Editor.Failure.reviewRelation) { try editor.replacingArguments(of: owner, with: order, claim: left) }
    for invalid: [Editor.Argument] in [order + [.insert(bed)], Array(order.dropFirst()),
                                       [.existing(claim), .insert(bed), .existing(left)]] {
        #expect(throws: Editor.Failure.reviewRelation) { try editor.replacingArguments(of: owner, with: invalid) }
    }
    let detached = try editor.explaining(owner, with: nil)
    #expect(detached.paths[reason] == nil)
    let inserted = try detached.replacingArguments(of: owner, with: [.insert(bed), .existing(claim), .existing(left)])
    #expect(inserted.paths[right] == nil && inserted.paths[left] == [.argument(3)])
    #expect(throws: Editor.Failure.danglingTarget) {
        try detached.replacingArguments(of: owner, with: [.existing(claim), .insert(bed), .existing(right)])
    }
    #expect(throws: Editor.Failure.cycle) { try detached.replacingArguments(of: left, with: [.existing(owner)]) }
    #expect(throws: Editor.Failure.repeatedKey) { try detached.replacingArguments(of: owner, with: order + order) }
    #expect(editor.story == walk && editor.paths[left] == [.argument(2)])
}

@Test func directionAndNestedReferences() throws {
    let bed = try Node(message: "Rose")
    let group = try Node(message: "", structure: .contrast, arguments: [bed, bed], relations: [bed])
    let garden = try Node(message: "", structure: .contrast, arguments: [bed, bed], relations: [group],
                          adjuncts: [.init(role: "exception", story: bed, target: [.relation(1), .argument(1)])])
    let edit = Editor(garden)
    let reason = try edit.key(at: [.relation(1)])
    let first = try edit.key(at: [.relation(1), .argument(1)])
    let second = try edit.key(at: [.relation(1), .argument(2)])
    let reverse: [Editor.Argument] = [.existing(second), .existing(first)]
    #expect(throws: Editor.Failure.reviewRelation) { try edit.replacingArguments(of: reason, with: reverse) }
    #expect(throws: Editor.Failure.outsideOwner) { try edit.replacingArguments(of: edit.key(at: []), with: reverse) }
    #expect(throws: Editor.Failure.danglingTarget) { try edit.explaining(edit.key(at: []), with: group) }
    let detached = try edit.explaining(reason, with: nil)
    let revised = try detached.replacingArguments(of: reason, with: reverse)
    #expect(revised.story.adjuncts[0].target == [.relation(1), .argument(2)])
}
