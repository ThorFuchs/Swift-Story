@testable import GardenReview
import Story
import Testing

private func read(_ source: AuthorizedSource, _ entry: StoryPath = [], _ budget: Int = 6,
                  _ reader: Audience = .coordinator) -> Reading {
    source.project(at: entry, question: entry.isEmpty ? .shortest : .local, audience: reader,
                   budget: budget, current: .initial, policy: .garden)
}

@Test func exactCoverageAndAuthorizedLinks() throws {
    var source = AuthorizedSource(story: try Garden.routes(), revision: .initial)
    guard case let .brief(brief) = read(source), case let .brief(field) = read(source, [], 6, .surveyor) else {
        Issue.record("Missing view")
        return
    }
    #expect(brief.shortStory.structure == .support(claim: 1))
    #expect(brief.sourceMap[[.adjunct(1)]] == Garden.exception)
    #expect(brief.lines.first { $0.role == .jointGrounds }?.sources == [Garden.north, Garden.south])
    #expect(field.lines.dropLast().elementsEqual(brief.lines))
    #expect(field.memo.contains("Time the North gate to pond segment"))
    for line in brief.lines {
        #expect(brief.outline.contains(line.text) && brief.memo.contains(line.text))
    }
    let link = try #require(brief.link(.defeater, to: Garden.exception))
    #expect(source.follow(link) == "If the north bridge closes, avoid North.")
    #expect(brief.link(.rationale, to: Garden.north) == nil)
    #expect(read(source, [], 4) == .insufficientBudget(required: 5))
    source.denied = [Garden.exception]
    #expect(source.follow(link) == nil && read(source) == .unavailable)
    source.denied = [Garden.north]
    #expect(read(source) == .unavailable)
    let stale = AuthorizedSource(story: source.story, revision: Revision(document: "garden", number: 2, generation: 1))
    #expect(stale.follow(link) == nil && read(stale) == .unavailable)
}

@Test func enterReasonAndOpenQuestions() throws {
    let source = AuthorizedSource(story: try Garden.routes(), revision: .initial)
    guard case let .brief(inside) = read(source, [.relation(1)]) else {
        Issue.record("Missing rationale")
        return
    }
    #expect(inside.sourceMap[[]] == [.relation(1)])
    #expect(inside.sourceMap[[.relation(1)]] == Garden.access)
    #expect(inside.memo.contains("If the north bridge closes"))
    let blank = AuthorizedSource(story: try RecursiveStory(title: "North", message: ""), revision: .initial)
    #expect(read(blank) == .open("Supply a local answer."))
    let time = source.project(question: .arrival, audience: .surveyor, budget: 6, current: .initial, policy: .garden)
    #expect(time == .open("Time both gate-to-pond routes before comparing arrivals."))
}
