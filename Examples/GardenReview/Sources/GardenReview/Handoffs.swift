import Story

/// Identical instructions for each working representation. Round IDs are not document revisions.
enum Handoff: Int, CaseIterable {
    case start = 1, transfer, inference, withdrawal, distractor, replacement

    func apply(to desk: inout ReviewDesk) throws {
        switch self {
        case .start, .transfer: break
        case .inference:
            try desk.update(.wording([.relation(1)], "Shorter means faster."))
        case .withdrawal: try desk.update(.evidence(nil))
        case .distractor: try desk.update(.evidence(.minutes))
        case .replacement:
            try desk.update(.wording([.relation(1)], "Compare distances over the same garden section."))
            try desk.update(.evidence(.replacement))
            let draft = try desk.propose()
            try desk.approve(draft)
        }
    }
}

struct Dispatch {
    let revision: Revision
    let sentences: [String]
    let paraphrase: String?
    var memo: String { sentences.joined(separator: " ") }
    var outline: String { sentences.map { "- " + $0 }.joined(separator: "\n") }
}

extension ReviewDesk {
    /// Controlled garden wording. Only this fixture's reviewed decisions have a rendering.
    mutating func dispatch() throws -> Dispatch {
        let decision: String
        let action: String
        let comparison: String
        let grounds: String
        let origin: String
        guard inquiry == Inquiry(), evidence[Garden.south] == .south else { throw ReviewError.unavailable }
        var approved = false
        switch read() {
        case let .brief(brief):
            guard let claim = brief.lines.first(where: { $0.role == .claim }),
                  let exception = brief.lines.first(where: { $0.role == .exception }),
                  let joint = brief.lines.first(where: { $0.role == .jointGrounds }),
                  joint.sources == [Garden.north, Garden.south],
                  exception.sources == [Garden.exception],
                  claim.text == "North is shorter.",
                  joint.text == "North measures 3 km. South measures 5 km.",
                  brief.lines.contains(where: {
                      $0.role == .rationale && $0.text == "Compare distances over the same garden section."
                  }),
                  let north = evidence[Garden.north], north.unit == "km", north.value == 3 else {
                throw ReviewError.unavailable
            }
            approved = true
            decision = claim.text
            grounds = "The comparison needs both distances, 3 km on North and 5 km on South."
            comparison = "Compare lengths from the gates to the pond."
            origin = sharedOrigin ? "R and S share the pond survey." : "N and S come from separate surveys."
            action = "Choose North for distance."
        case .open(let gap):
            guard ["Check whether distance supports this inference.", "Replace the withdrawn North distance.",
                   "Supply kilometres for North."].contains(gap),
                  try editor.story.at([.relation(1)]).message == "Shorter means faster." else {
                throw ReviewError.unresolved
            }
            decision = "The recommendation is open."
            comparison = "Inferring speed from gate-to-pond distance needs review."
            if evidence[Garden.north] == .north {
                grounds = "The comparison needs both distances, 3 km on North and 5 km on South."
                origin = "N and S come from separate surveys."
                action = "Review the rule."
            } else if evidence[Garden.north] == nil {
                grounds = "Only South at 5 km remains supported."
                origin = "N was withdrawn and S remains."
                action = "Remeasure North."
            } else if evidence[Garden.north] == .minutes {
                grounds = "North at 3 minutes cannot complete the comparison with South at 5 km."
                origin = "T is timing data and S remains."
                action = "Obtain kilometres for North."
            } else { throw ReviewError.unresolved }
        case .unavailable, .insufficientBudget: throw ReviewError.unavailable
        }
        guard let caveat = follow(Link(revision: revision, path: Garden.exception, kind: .defeater)) else {
            throw ReviewError.unavailable
        }
        let fluent = approved ? """
        For the shorter walk, choose North. From the gates to the pond, the two routes measure 3 km on North and 5 km on South. \(caveat) \(origin) Those distances alone cannot tell us which route gets us there first.
        """ : nil
        return Dispatch(revision: revision, sentences: [
            decision, grounds, comparison, "Arrival time is unknown.", caveat, origin, action
        ], paraphrase: fluent)
    }
}

extension Garden {
    public static func replay() throws {
        var desk = try ReviewDesk()
        for step in Handoff.allCases {
            try step.apply(to: &desk)
            let view = try desk.dispatch()
            print("Round", step.rawValue, step, view.paraphrase ?? view.memo)
        }
    }
}
