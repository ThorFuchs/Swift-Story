import Story
import Testing

@Test func foldPreservesRolesAndSlots() throws {
    let bed = try RecursiveStory(message: "Rose")
    let walk = try RecursiveStory(message: "", structure: .support(claim: 2), arguments: [bed, bed],
                                  relations: [nil], adjuncts: [.init(role: "note", story: bed, target: [.argument(1)])])
    var seen: [StoryPath] = []
    let output: [StoryRole] = try walk.fold(context: 0, refine: { depth, _, _ in depth + 1 },
                                           mandatory: { path, _ in path.last == .adjunct(1) }) { input in
        seen.append(input.path)
        #expect(input.context == input.path.count)
        if input.path.isEmpty {
            #expect(input.missingSlots == [1])
            #expect(input.mandatory == [[.adjunct(1)]])
        }
        return input.children.map(\.role)
    }
    #expect(output == [.ground, .claim, .adjunct(role: "note", target: [.argument(1)])])
    #expect(seen == [[.argument(1)], [.argument(2)], [.adjunct(1)], []])
}
