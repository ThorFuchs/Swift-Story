@testable import GardenReview
import Foundation
import Story
import Testing

private func findings(_ text: String, _ round: Int, _ expected: Meaning) -> [Finding] {
    Sidecar(round: round, text: text).compare(text, round: round, against: expected)
}

@Test func matchedPresentationsAndMutations() throws {
    let truth = try ledger()
    var desk = try ReviewDesk()
    for step in Handoff.allCases {
        try step.apply(to: &desk)
        let view = try desk.dispatch()
        let round = step.rawValue
        let expected = try #require(truth[round])
        #expect(view.revision == desk.revision)
        #expect(findings(view.outline, round, expected).isEmpty)
        #expect(findings(view.memo, round, expected).isEmpty)
        if [.start, .transfer, .replacement].contains(step) {
            let paragraph = try #require(view.paraphrase)
            #expect(findings(paragraph, round, expected).isEmpty)
            #expect(Sidecar(round: round, text: view.memo).compare(paragraph, round: round,
                                                                  against: expected).first?.field == "review")
        } else {
            #expect(view.paraphrase == nil)
        }
        if step == .start {
            let alternative = view.sentences.reversed().joined(separator: " ")
                .replacingOccurrences(of: "North is shorter.", with: "North is the shorter walk.")
            #expect(findings(alternative, round, expected).isEmpty)
            let original = Sidecar(round: round, text: view.memo)
            let mutations = [
                ("North is shorter.", "North is faster.", "comparator"),
                ("North is shorter.", "North is longer.", "comparator"),
                ("Arrival time is unknown.", "North definitely arrives first.", "uncertainty"),
                ("If the north bridge closes, avoid North. ", "", "exception"),
                ("The comparison needs both distances, 3 km on North and 5 km on South.",
                 "Either 3 km on North or 5 km on South proves the choice.", "grounds")
            ]
            for (phrase, replacement, field) in mutations {
                let text = view.memo.replacingOccurrences(of: phrase, with: replacement)
                #expect(text.filter(\.isNumber) == view.memo.filter(\.isNumber))
                #expect(findings(text, round, expected).contains { $0.field == field })
                #expect(original.compare(text, round: round, against: expected).first?.field == "review")
            }
            #expect(original.compare(view.memo, round: 2, against: expected).first?.field == "review")
            #expect(findings(view.memo + " A new shortcut may exist.", round, expected).first?.field == "review")
        }
    }
}

@Test func historyControlsAndRecovery() throws {
    let truth = try ledger()
    for seeded in [false, true] {
        var story = try StoryEditorTrial()
        var memo = MemoEditor()
        var flat = SurveyCard()
        var faults: [String: [Finding]] = [:]
        for step in Handoff.allCases {
            // Complete each independent handoff before loading that round's expected labels.
            let regenerated = try story.apply(step, seeded: seeded)
            memo.apply(step, seeded: seeded)
            flat.apply(step, seeded: seeded)
            let id = step.rawValue
            let expected = try #require(truth[id])
            for (name, text) in [("Story", regenerated), ("Memo", memo.prose), ("Flat", flat.memo)] {
                let differences = findings(text, id, expected)
                if !seeded || step == .replacement { #expect(differences.isEmpty) }
                faults[name, default: []].append(contentsOf: differences)
            }
        }
        if seeded {
            for (name, rounds, field) in [("Memo", [2, 3], "comparator"), ("Story", [2, 3], "exception"),
                                          ("Flat", [4], "grounds")] {
                let issues = try #require(faults[name])
                let first = try #require(issues.first)
                #expect(first.field == field)
                #expect(Set(issues.map(\.round)) == Set(rounds))
                let last = try #require(issues.last)
                print(name, first, "affected rounds", Set(issues.map(\.round)).sorted(), "recovered", last.round + 1)
            }
        }
    }
}

@Test func pendingOrDeniedViewsCannotBeRepublished() throws {
    var desk = try ReviewDesk()
    try desk.update(.permission(false))
    #expect(throws: ReviewError.unavailable) { try desk.dispatch() }
    var changed = try ReviewDesk()
    try changed.update(.removeAccess)
    #expect(throws: ReviewError.unresolved) { try changed.dispatch() }
}
