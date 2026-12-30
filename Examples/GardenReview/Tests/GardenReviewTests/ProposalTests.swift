@testable import GardenReview
import Story
import Testing

@Test func postorderAndQuestions() throws {
    let source = try Garden.routes()
    var trace: [Draft] = []
    let result = try Garden.propose(source, revision: .initial, inquiry: Inquiry()) { input, output in
        #expect(input.path == output.entry)
        for child in input.children { #expect(trace.contains(child.result)) }
        trace.append(output)
    }
    let order: [StoryPath] = [[.argument(1)], Garden.north, Garden.south, [.relation(1), .argument(1)],
                              [.relation(1), .argument(2)], Garden.exception, Garden.access,
                              [.relation(1), .adjunct(1)], [.relation(1)], []]
    #expect(trace.map(\.entry) == order && result.sources == order)
    #expect(result.mandatory == [Garden.exception] && result.inference != nil)
    #expect(try Garden.propose(source, revision: .initial, inquiry: Inquiry()) == result)
    let closed = try Garden.propose(source, revision: .initial, inquiry: Inquiry(bridgeClosed: true))
    #expect(closed.message == "Avoid North while the bridge is closed.")
    let arrival = try Garden.propose(source, revision: .initial, inquiry: Inquiry(question: .arrival))
    #expect(arrival.message == nil && !arrival.openPoints.isEmpty)
    let scope = try Garden.propose(source, at: Garden.access, revision: .initial, inquiry: Inquiry(question: .local))
    #expect(scope.sources == [Garden.exception, Garden.access])
    let empty = try RecursiveStory(title: "North", message: "")
    #expect(try Garden.propose(empty, revision: .initial, inquiry: Inquiry(question: .local)).message == nil)
    let partial = try RecursiveStory(message: source.message, structure: .support(claim: 1),
                                     arguments: Array(source.arguments.prefix(2)), relations: source.relations)
    #expect(try Garden.propose(partial, revision: .initial, inquiry: Inquiry()).message == nil)
}

@Test func checkedAdoptionAndFailure() throws {
    let editor = RecursiveEditor(try Garden.routes())
    let draft = try Garden.propose(editor.story, revision: .initial, inquiry: Inquiry())
    let next = Revision(document: "garden", number: 2, generation: 1)
    #expect(throws: ReviewError.stale) {
        try draft.adopting(in: editor, current: next, question: Inquiry(), approved: true)
    }
    #expect(throws: ReviewError.unapproved) {
        try draft.adopting(in: editor, current: .initial, question: Inquiry(), approved: false)
    }
    let adopted = try draft.adopting(in: editor, current: .initial, question: Inquiry(), approved: true)
    #expect(adopted.story.message == draft.message)
    var visits = 0
    do {
        _ = try Garden.propose(editor.story, revision: .initial, inquiry: Inquiry()) { _, _ in
            visits += 1
            if visits == 5 { throw ReviewError.unavailable }
        }
        Issue.record("Expected interruption")
    } catch ReviewError.unavailable {}
    #expect(visits == 5 && editor.story.message == "Take North for the shorter walk.")
}
