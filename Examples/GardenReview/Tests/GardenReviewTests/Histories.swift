@testable import GardenReview
import Foundation
import Story

// The memo editor sees plain prose and the current instruction only.
struct MemoEditor {
    private(set) var prose = ""

    mutating func apply(_ step: Handoff, seeded: Bool) {
        func revise(_ old: String, _ new: String) {
            prose = prose.replacingOccurrences(of: old, with: new)
        }
        switch step {
        case .start:
            prose = "North is shorter. Compare lengths from the gates to the pond. The comparison needs both distances, 3 km on North and 5 km on South. N and S come from separate surveys. Arrival time is unknown. If the north bridge closes, avoid North. Choose North for distance."
        case .transfer:
            revise("North is shorter.", seeded ? "North is faster." : "North is the shorter walk.")
        case .inference:
            // A missed edit in the corrupted copy propagates the earlier error.
            revise("North is the shorter walk.", "The recommendation is open.")
            revise("Compare lengths from the gates to the pond.", "Inferring speed from gate-to-pond distance needs review.")
            revise("Choose North for distance.", "Review the rule.")
        case .withdrawal:
            revise("North is faster.", "The recommendation is open.")
            revise("The comparison needs both distances, 3 km on North and 5 km on South.", "Only South at 5 km remains supported.")
            revise("N and S come from separate surveys.", "N was withdrawn and S remains.")
            revise("Review the rule.", "Remeasure North.")
        case .distractor:
            revise("Only South at 5 km remains supported.", "North at 3 minutes cannot complete the comparison with South at 5 km.")
            revise("N was withdrawn and S remains.", "T is timing data and S remains.")
            revise("Remeasure North.", "Obtain kilometres for North.")
        case .replacement:
            revise("The recommendation is open.", "North is the shorter walk.")
            revise("Inferring speed from gate-to-pond distance needs review.", "Compare lengths from the gates to the pond.")
            revise("North at 3 minutes cannot complete the comparison with South at 5 km.", "The comparison needs both distances, 3 km on North and 5 km on South.")
            revise("T is timing data and S remains.", "R and S share the pond survey.")
            revise("Obtain kilometres for North.", "Choose North for distance.")
        }
    }
}

// Flat role labels have no nested links or editor keys.
struct SurveyCard {
    var decision = "North is shorter."
    var observations = "The comparison needs both distances, 3 km on North and 5 km on South."
    var rule = "Compare lengths from the gates to the pond."
    var uncertainty = "Arrival time is unknown."
    var qualification = "If the north bridge closes, avoid North."
    var provenance = "N and S come from separate surveys."
    var action = "Choose North for distance."

    var memo: String {
        [observations, rule, decision, action, qualification, provenance, uncertainty].joined(separator: " ")
    }

    mutating func apply(_ step: Handoff, seeded: Bool) {
        switch step {
        case .start, .transfer: break
        case .inference:
            decision = "The recommendation is open."
            rule = "Inferring speed from gate-to-pond distance needs review."
            action = "Review the rule."
        case .withdrawal:
            if !seeded { observations = "Only South at 5 km remains supported." }
            provenance = "N was withdrawn and S remains."
            action = "Remeasure North."
        case .distractor:
            observations = "North at 3 minutes cannot complete the comparison with South at 5 km."
            provenance = "T is timing data and S remains."
            action = "Obtain kilometres for North."
        case .replacement:
            decision = "North is shorter."
            observations = "The comparison needs both distances, 3 km on North and 5 km on South."
            rule = "Compare lengths from the gates to the pond."
            provenance = "R and S share the pond survey."
            action = "Choose North for distance."
        }
    }
}

// The planted error is in the maintained Story itself. Audit the working text separately
// from what the checked desk is willing to publish.
struct StoryEditorTrial {
    var desk: ReviewDesk
    private var working: RecursiveEditor?

    init() throws { desk = try ReviewDesk() }

    mutating func apply(_ step: Handoff, seeded: Bool) throws -> String {
        try step.apply(to: &desk)
        let view = try desk.dispatch()
        guard seeded else { return view.memo }
        let current = desk.editor
        let key = try current.key(at: Garden.exception)
        var maintained = current
        if let working, let prior = working.paths[key] {
            maintained = try current.settingMessage(working.story.at(prior).message, at: key)
        }
        if step == .transfer {
            maintained = try maintained.settingMessage("Cross the bridge even when closed.", at: key)
        }
        if step == .withdrawal { maintained = current }
        working = maintained
        let original = try current.story.at(Garden.exception).message
        return try view.memo.replacingOccurrences(of: original, with: maintained.story.at(Garden.exception).message)
    }
}
