import Story
import Testing

@Test func ownerSupportRetainsJointGrounds() throws {
    let gate = try StoryV3(question: "Which gate?", answer: "North")
    let three = try StoryV3(answer: "North", structure: .ownerSupport, arguments: [gate, gate, gate],
                            relations: [gate], adjuncts: [.init(role: "note", story: gate, target: [.argument(2)])])
    let original = StoryV3Editor(three)
    let root = try original.key(at: [])
    let a = try original.key(at: [.argument(1)])
    let b = try original.key(at: [.argument(2)])
    let c = try original.key(at: [.argument(3)])
    let swapped = try original.replacingArguments(of: root, with: [.existing(b), .existing(a), .existing(c)])
    #expect(swapped.paths[b] == [.argument(1)])
    #expect(swapped.story.adjuncts[0].target == [.argument(1)])
    #expect(three.adjuncts[0].target == [.argument(2)])
    #expect(throws: StoryV3Editor.Failure.reviewRelation) {
        try swapped.replacingArguments(of: root, with: [.existing(b), .existing(a), .insert(gate)])
    }
    let detached = try swapped.explaining(root, with: nil)
    #expect(throws: StoryV3Editor.Failure.danglingTarget) {
        try detached.replacingArguments(of: root, with: [.existing(a), .existing(c)])
    }
    let roles: [StoryRole] = try three.fold(context: ()) { $0.children.map(\.role) }
    #expect(roles == [.ground, .ground, .ground, .rationale(slot: 1), .adjunct(role: "note", target: [.argument(2)])])
    let note = try swapped.key(at: [.adjunct(1)])
    let changed = try swapped.settingAnswer(nil, at: note)
    #expect(try changed.story.at([.adjunct(1)]).answer == nil)
    #expect(swapped.story.adjuncts[0].story == gate)
}

@Test func v3ExplainedDirectionAndClaim() throws {
    let gate = try StoryV3(answer: "Open")
    for shape: StoryV3.Structure in [.contrast, .support(claim: 1)] {
        let start = StoryV3Editor(try StoryV3(answer: nil, structure: shape, arguments: [gate, gate], relations: [gate]))
        let root = try start.key(at: [])
        let a = try start.key(at: [.argument(1)])
        let b = try start.key(at: [.argument(2)])
        #expect(throws: StoryV3Editor.Failure.reviewRelation) {
            try start.replacingArguments(of: root, with: [.existing(b), .existing(a)],
                                         claim: shape == .contrast ? nil : b)
        }
        let updated = try start.explaining(root, with: nil)
            .replacingArguments(of: root, with: [.existing(b), .existing(a)])
        #expect(updated.story.structure == (shape == .contrast ? .contrast : .support(claim: 2)))
        #expect(updated.story.relations == [nil])
        #expect(throws: StoryV3Editor.Failure.unknownKey) {
            try updated.settingQuestion("Which gate?", at: start.key(at: [.relation(1)]))
        }
    }
}
