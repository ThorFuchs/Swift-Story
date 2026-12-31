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
