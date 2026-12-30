import Foundation
import Story
import Testing
@testable import GardenReview

@Test func gardenFromV1ToReviewedBrief() throws {
    let north = try Story(
        title: "North", message: "North measures 3 km.", content: "", structure: .contrast,
        arguments: [Story(title: "Gate", message: "1 km", content: "Gate to rose bed"),
                    Story(title: "Pond", message: "2 km", content: "Rose bed to pond")],
        relations: [nil])
    let south = try Story(title: "South", message: "South measures 5 km.", content: "")
    let routes = try Story(title: "Garden", message: "Take North.", content: "",
                           structure: .contrast, arguments: [north, south], relations: ["Check access."])
    let bytes = try JSONEncoder().encode(routes)
    let lifted = try RecursiveStory(lifting: JSONDecoder().decode(Story.self, from: bytes))
    #expect(try lifted.at(arguments: [1, 2]).content == "Rose bed to pond")
    #expect(try lifted.at([.relation(1)]).message == "Check access.")

    // The ordered gate checks refer to North and South respectively.
    let gate = try RecursiveStory(message: "Open")
    let access = try RecursiveStory(title: "Gate checks", message: "Both gates are open.",
                                    structure: .contrast, arguments: [gate, gate],
                                    relations: [RecursiveStory(message: "Use the shortest open walk.")])
    let start = RecursiveEditor(lifted)
    let source = try start.explaining(start.key(at: []), with: access)
    let reason: StoryPath = [.relation(1)]
    let first = reason + [.argument(1)]
    let second = reason + [.argument(2)]
    let a = try source.key(at: first)
    let b = try source.key(at: second)
    #expect(a != b)
    let changed = try source.settingMessage("Closed", at: a)
    #expect(changed.paths[b] == second)
    #expect(try changed.story.at(second) == gate)
    #expect(changed.story.arguments == source.story.arguments)

    let dependencies = ReviewDesk.dependencies(changed.story)
    #expect(dependencies[first] == [reason])
    #expect(dependencies[reason] == [[]])
    let policy = EditorialPolicy(required: { _, _ in [] }, action: { _, _, _ in nil })
    let stamp = Revision(document: "garden", number: 2, generation: 1)
    let pending = AuthorizedSource(story: changed.story, revision: stamp,
                                   pending: [reason: "Review access.", []: "Review the route."])
    #expect(pending.project(question: .shortest, audience: .coordinator, budget: 3,
                            current: stamp, policy: policy) == .open("Review the route."))
    #expect(pending.follow(Link(revision: stamp, path: reason, kind: .rationale)) == nil)

    var proposals: [(StoryPath, String)] = []
    let answer: String = try changed.story.fold(context: ()) { input in
        let text: String
        if input.path == reason {
            guard input.children.map(\.result) == ["Closed", "Open", "Use the shortest open walk."] else {
                throw ReviewError.unresolved
            }
            text = "North is closed and South is open."
        } else if input.path.isEmpty {
            guard input.children.first(where: { $0.role == .rationale(slot: 1) })?.result ==
                    "North is closed and South is open." else { throw ReviewError.unresolved }
            text = "Take South."
        } else { return input.story.message }
        proposals.append((input.path, text))
        return text
    }
    #expect(proposals.map { $0.0 } == [reason, []])
    #expect(changed.story.message == "Take North.") // Proposing does not publish.
    var reviewed = changed
    for (path, text) in proposals {
        reviewed = try reviewed.settingMessage(text, at: reviewed.key(at: path))
    }

    let accepted = Revision(document: "garden", number: 3, generation: 1)
    let reopened = try JSONDecoder().decode(RecursiveStory.self, from: JSONEncoder().encode(reviewed.story))
    let reader = AuthorizedSource(story: reopened, revision: accepted)
    guard case let .brief(brief) = reader.project(question: .shortest, audience: .coordinator,
                                                 budget: 3, current: accepted, policy: policy) else {
        throw ReviewError.unavailable
    }
    #expect(brief.shortStory.message == answer && answer == "Take South.")
    let path = try #require(brief.sourceMap[reason])
    let link = try #require(brief.link(.rationale, to: path))
    #expect(reader.follow(Link(revision: stamp, path: path, kind: .rationale)) == nil)
    #expect(path == reason && reader.follow(link) == "North is closed and South is open.")
    #expect(try reopened.at(path + [.argument(1)]).message == "Closed")
    #expect(try reopened.at(path + [.argument(2)]).message == "Open")
    #expect(try JSONDecoder().decode(Story.self, from: bytes) == routes)
}
