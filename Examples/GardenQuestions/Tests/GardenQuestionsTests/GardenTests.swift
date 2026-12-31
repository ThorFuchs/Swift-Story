import Foundation
import Story
import Testing
@testable import GardenQuestions

@Test func analyticalProfile() throws {
    let tree = try Garden.comparison()
    try Garden.checkQuestions(tree)
    let reason = try tree.at([.relation(1)])
    #expect(reason.arguments[0] == reason.arguments[1])
    let key = try reason.at([.relation(1)])
    #expect(key.adjuncts[0].target == [.argument(2)])
    #expect(try key.at([.adjunct(1)]).answer == "Only while the pond bridge is open.")
    let blank = try StoryV3(question: "  ", answer: nil)
    let invalid = try StoryV3(question: "Which path is faster?", answer: nil, structure: .contrast,
                              arguments: tree.arguments, relations: [blank])
    #expect(throws: Garden.Failure.self) { try Garden.checkQuestions(invalid) }
    let open = try StoryV3(question: "Which path is faster?", answer: nil)
    #expect(try JSONDecoder().decode(StoryV3.self, from: JSONEncoder().encode(open)).answer == nil)
}

@Test func occurrenceHistory() throws {
    let source = try Garden.comparison()
    let start = StoryV3Editor(source)
    let reason: StoryPath = [.relation(1)]
    let owner = try start.key(at: reason)
    let a = try start.key(at: reason + [.argument(1)])
    let b = try start.key(at: reason + [.argument(2)])
    let map = try start.key(at: reason + [.argument(3)])
    #expect(a != b)
    let swap = try start.replacingArguments(of: owner, with: [.existing(b), .existing(a), .existing(map)])
    #expect(swap.story == source)
    #expect(swap.paths[a] == reason + [.argument(2)])
    #expect(swap.paths[b] == reason + [.argument(1)])
    let nested = reason + [.relation(1)]
    let key = try swap.key(at: nested)
    let edited = try swap.settingQuestion("Where are G and P?", at: key)
    #expect(try edited.story.at(nested).answer == source.at(nested).answer)
    #expect(try edited.story.at(nested).question == "Where are G and P?")
    #expect(try edited.story.at(nested).relations == [nil])
    #expect(throws: RecursiveStory.Failure.absentExplanation(1)) { try edited.key(at: nested + [.relation(1)]) }
    let history = [start, swap, edited]
    let detached = try edited.explaining(owner, with: nil)
    let removed = try detached.replacingArguments(of: owner, with: [.existing(b), .existing(map)])
    #expect(removed.paths[a] == nil && removed.paths[b] == reason + [.argument(1)])
    #expect(throws: StoryV3Editor.Failure.unknownKey) { try removed.settingAnswer("G to P.", at: a) }
    let undo = history[1]
    #expect(undo.paths[a] == reason + [.argument(2)])
    #expect(start.paths[a] == reason + [.argument(1)])
    #expect(try start.story.at(nested).question == "What do the marks mean?")
    #expect(try JSONDecoder().decode(StoryV3.self, from: JSONEncoder().encode(edited.story)) == edited.story)
}

@Test func projectionAndReview() throws {
    let source = try Garden.comparison()
    var desk = GardenDesk(source)
    let short = try desk.read(.brief, words: 40)
    let fields = try [GardenDesk.Query.headline, .question, .answer].flatMap { try desk.read($0, words: 10).lines }
    #expect(Array(short.lines.prefix(3)) == fields)
    let caveat: StoryPath = [.relation(1), .relation(1), .adjunct(1)]
    #expect(short.lines.last?.path == caveat)
    let cost = short.lines.map(\.text).joined(separator: " ").split(separator: " ").count
    #expect(throws: GardenDesk.Failure.shortfall(required: cost)) { try desk.read(.brief, words: cost - 1) }
    let detail = try desk.read(.detail, words: 200)
    #expect(detail.lines.dropFirst(3).map(\.path) == [
        [.argument(1)], [.argument(2)], [.relation(1)], [.relation(1), .argument(1)],
        [.relation(1), .argument(2)], [.relation(1), .argument(3)], [.relation(1), .relation(1)],
        [.relation(1), .relation(1), .argument(1)], [.relation(1), .relation(1), .argument(2)], caveat
    ])
    var prose = try desk.memo()
    prose += " North is faster."
    #expect(desk.editor.story == source)
    #expect(try desk.memo() != prose)
    try desk.propose("Take North for distance.")
    #expect(desk.editor.story.question == source.question)
    #expect(throws: GardenDesk.Failure.stale) { try desk.current(short) }
    #expect(throws: GardenDesk.Failure.review) { try desk.memo() }
    #expect(try desk.read(.headline, words: 5).lines[0].text == "Headline under review")
    let proposed = try desk.read(.brief, words: 40)
    try desk.ask("Which path is faster?")
    #expect(throws: GardenDesk.Failure.stale) { try desk.current(proposed) }
    #expect(try desk.read(.answer, words: 1).lines[0].text == "Open")
    let reopened = try JSONDecoder().decode(StoryV3.self, from: JSONEncoder().encode(desk.editor.story))
    #expect(reopened.question == "Which path is faster?")
    #expect(reopened.answer == nil)
    #expect(reopened.arguments == source.arguments && reopened.relations == source.relations)
    #expect(source.answer == "North is shorter.")
}
