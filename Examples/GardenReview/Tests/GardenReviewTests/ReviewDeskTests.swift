@testable import GardenReview
import Foundation
import Story
import Testing

private func brief(_ desk: inout ReviewDesk) throws -> Brief {
    guard case let .brief(value) = desk.read() else { throw ReviewError.unavailable }
    return value
}

@Test func wordingIsOnlyAProposal() throws {
    var desk = try ReviewDesk()
    let memo = try brief(&desk)
    let link = try #require(memo.link(.rationale, to: [.relation(1)]))
    let old = try desk.propose()
    let edit = Suggestion(revision: desk.revision, source: link.path, text: "Shorter means faster.")
    let prose = memo.memo.replacingOccurrences(of: "shorter", with: "faster")
    #expect(prose != memo.memo)
    #expect(try brief(&desk) == memo)
    try desk.submit(edit)
    #expect(desk.selection == nil && desk.follow(link) == nil)
    #expect(desk.reused.isSuperset(of: [Garden.north, Garden.south]))
    #expect(desk.pending[[.argument(1)]] != nil)
    #expect(desk.read() == .open("Check whether distance supports this inference."))
    var ran: [StoryPath] = []
    let draft = try desk.propose { ran.append($0) }
    #expect(ran == [[.argument(1)], [.relation(1)], []])
    #expect(draft.message == nil)
    #expect(throws: ReviewError.unresolved) { try desk.approve(draft) }
    #expect(throws: ReviewError.stale) { try desk.approve(old) }
    #expect(throws: ReviewError.stale) { try desk.submit(edit) }
}

@Test func withdrawalUnitsReplacementAndOrigin() throws {
    var desk = try ReviewDesk()
    let old = try desk.propose()
    try desk.update(.evidence(nil))
    #expect(desk.read() == .open("Replace the withdrawn North distance."))
    #expect(throws: ReviewError.unresolved) { try desk.propose() }
    try desk.update(.evidence(.minutes))
    #expect(desk.read() == .open("Supply kilometres for North."))
    #expect(throws: ReviewError.unresolved) { try desk.propose() }
    try desk.update(.evidence(.replacement))
    #expect(desk.read() == .open("Review the new North survey."))
    #expect(desk.reused.contains(Garden.south) && !desk.reused.contains(Garden.north))
    #expect(desk.sharedOrigin && desk.evidence[Garden.south] == .south)
    #expect(desk.history.first?.evidence[Garden.north] == .north)
    #expect(throws: ReviewError.stale) { try desk.approve(old) }
    let fresh = try desk.propose()
    try desk.approve(fresh)
    let current = try brief(&desk)
    let link = try #require(current.link(.detail, to: Garden.north))
    #expect(desk.follow(link)?.contains("record R") == true)
}

@Test func generationsUndoAndExternalReplacement() throws {
    var desk = try ReviewDesk()
    let accepted = try brief(&desk)
    let link = try #require(accepted.link(.detail, to: Garden.north))
    let old = try desk.propose()
    try desk.update(.permission(false))
    #expect(desk.revision.number == old.revision.number && desk.revision.generation != old.revision.generation)
    #expect(desk.read() == .unavailable && desk.follow(link) == nil)
    #expect(throws: ReviewError.stale) { try desk.approve(old) }
    #expect(throws: ReviewError.unavailable) { try desk.propose() }
    try desk.update(.undo)
    #expect(desk.read() == .unavailable)
    #expect(throws: ReviewError.stale) { try desk.approve(old) }
    var imported = try ReviewDesk()
    let late = try imported.propose()
    let equal = imported.editor.story
    try imported.update(.external(equal))
    #expect(imported.reused.isEmpty && imported.follow(link) == nil)
    #expect(throws: ReviewError.stale) { try imported.approve(late) }
    #expect(imported.read() == .open("Bind and review the imported observations."))
}

@Test func targetedChangesAndAtomicFailure() throws {
    var desk = try ReviewDesk()
    let original = try brief(&desk)
    let paths = desk.editor.paths
    #expect(throws: (any Error).self) { try desk.update(.wording([.argument(0)], "Rose")) }
    #expect(desk.history.isEmpty && desk.editor.paths == paths && desk.revision == .initial)
    #expect(try brief(&desk) == original)
    try desk.update(.caption("Pond map"))
    #expect(desk.pending.isEmpty && desk.reused.count == paths.count)
    let retained = try brief(&desk)
    #expect(retained.memo == original.memo && retained.revision != original.revision)
    let beforeQuestion = try desk.propose()
    try desk.update(.question(Inquiry(question: .arrival)))
    #expect(desk.reused.isSuperset(of: [Garden.north, Garden.south]))
    #expect(throws: ReviewError.stale) { try desk.approve(beforeQuestion) }
    #expect(try desk.propose().message == nil)
    var finding = try ReviewDesk()
    try finding.update(.wording(Garden.north, "North measures 6 km."))
    #expect(finding.reused.contains(Garden.south) && finding.pending[[]] != nil)
    #expect(try finding.propose().message == nil)
    var lost = try ReviewDesk()
    try lost.update(.removeAccess)
    #expect(lost.read() == .open("Recover the bridge exception."))
    #expect(try lost.propose().message == nil)
    var targeted = try ReviewDesk()
    try targeted.update(.wording([.relation(1), .adjunct(1)], "Check both signs."))
    #expect(targeted.pending[[.relation(1), .argument(1)]] != nil)
    #expect(targeted.pending[[.relation(1)]] != nil && targeted.pending[[]] != nil)
}
