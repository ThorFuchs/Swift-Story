import Story

enum Question: Equatable {
    case shortest, arrival, local
}

struct Inquiry: Equatable {
    var question: Question = .shortest
    var bridgeClosed = false
}

enum ReviewError: Error, Equatable {
    case stale, unresolved, unapproved, unavailable
}

struct Draft: Equatable {
    let revision: Revision
    let inquiry: Inquiry
    let entry: StoryPath
    let sources: [StoryPath]
    let mandatory: [StoryPath]
    let message: String?
    let openPoints: [String]
    let inference: String?

    func adopting(in editor: RecursiveEditor, current: Revision, question: Inquiry,
                  approved: Bool) throws -> RecursiveEditor {
        guard revision == current, inquiry == question else { throw ReviewError.stale }
        guard approved else { throw ReviewError.unapproved }
        guard let message, openPoints.isEmpty else { throw ReviewError.unresolved }
        return try editor.settingMessage(message, at: editor.key(at: entry))
    }
}

extension Garden {
    static let access: StoryPath = [.relation(1), .relation(1)]
    static let exception = access + [.adjunct(1)]
    static let north: StoryPath = [.argument(2)]
    static let south: StoryPath = [.argument(3)]

    // A deliberately narrow reducer for reviewed garden statements, with no free-text parsing.
    static func propose(_ source: RecursiveStory, at entry: StoryPath = [], revision: Revision,
                        inquiry: Inquiry, reuse: [StoryPath: Draft] = [:],
                        log: (FoldInput<Inquiry, Draft>, Draft) throws -> Void = { _, _ in }) throws -> Draft {
        try source.fold(at: entry, context: inquiry, refine: { context, _, _ in
            Inquiry(question: .local, bridgeClosed: context.bridgeClosed)
        }, mandatory: { path, _ in path == exception }) { input in
            // The desk proves correspondence and excludes changed dependencies before reuse.
            if let prior = reuse[input.path], prior.inquiry == input.context, !input.path.isEmpty {
                return Draft(revision: revision, inquiry: input.context, entry: input.path, sources: prior.sources,
                             mandatory: prior.mandatory, message: prior.message, openPoints: prior.openPoints,
                             inference: prior.inference)
            }
            let children = input.children
            let sources = children.flatMap { $0.result.sources } + [input.path]
            var answer: String? = input.story.message.isEmpty ? nil : input.story.message
            var open = children.flatMap { $0.result.openPoints }
            var inference: String?
            switch input.context.question {
            case .local:
                if answer == nil { open.append("Supply a local answer at \(input.path).") }
            case .arrival:
                answer = nil
                open.append("Measure travel times from each gate to the pond.")
            case .shortest:
                answer = nil
                let grounds = children.filter { $0.role == .ground }.compactMap { $0.result.message }
                let rationale = children.first { $0.role == .rationale(slot: 1) }?.result
                if grounds.sorted() != ["North measures 3 km.", "South measures 5 km."] {
                    open.append("Check both gate-to-pond distances in km.")
                } else if rationale?.message != "Compare distances over the same garden section." ||
                            !input.mandatory.contains(exception) {
                    open.append("Review the comparison and bridge access rule.")
                } else if open.isEmpty {
                    inference = "Joint distances establish length only."
                    answer = input.context.bridgeClosed ? "Avoid North while the bridge is closed." :
                        "Choose North for distance if the bridge is open."
                }
            }
            let draft = Draft(revision: revision, inquiry: input.context, entry: input.path, sources: sources,
                              mandatory: input.mandatory, message: answer, openPoints: open, inference: inference)
            try log(input, draft)
            return draft
        }
    }

    public static func showDrafts() throws {
        let routes = try routes()
        for question: Question in [.shortest, .arrival] {
            let draft = try propose(routes, revision: .initial, inquiry: Inquiry(question: question))
            print(question, draft.message ?? draft.openPoints.joined(separator: " "))
        }
    }
}
