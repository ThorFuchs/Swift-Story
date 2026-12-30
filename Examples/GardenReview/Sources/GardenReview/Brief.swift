import Story

enum Audience { case coordinator, surveyor }
enum FollowUp: Equatable { case detail, rationale, defeater }

struct Link: Equatable {
    let revision: Revision
    let path: StoryPath
    let kind: FollowUp
}

struct Proposition: Equatable {
    enum Role: String { case answer, claim, jointGrounds, contrast, rationale, exception, action }
    let role: Role
    let text: String
    let sources: [StoryPath]
}

struct Brief: Equatable {
    let revision: Revision
    let entry: StoryPath
    let question: Question
    let structure: Story.Structure
    let lines: [Proposition]
    let shortStory: RecursiveStory
    let sourceMap: [StoryPath: StoryPath]

    var outline: String { lines.map { "- **\($0.role.rawValue)** \($0.text)" }.joined(separator: "\n") }
    var memo: String { lines.map(\.text).joined(separator: " ") }

    func link(_ kind: FollowUp, to path: StoryPath) -> Link? {
        guard lines.contains(where: { line in
            guard line.sources.contains(path) else { return false }
            switch kind {
            case .detail: return true
            case .rationale: return line.role == .rationale
            case .defeater: return line.role == .exception
            }
        }) else { return nil }
        return Link(revision: revision, path: path, kind: kind)
    }
}

enum Reading: Equatable {
    case brief(Brief)
    case open(String)
    case insufficientBudget(required: Int)
    case unavailable
}

struct EditorialPolicy: Sendable {
    // The host chooses mandatory paths and a reader-specific next action.
    let required: @Sendable (StoryPath, RecursiveStory) -> [StoryPath]
    let action: @Sendable (Audience, Question, StoryPath) -> Proposition?

    static let garden = EditorialPolicy(required: { entry, _ in
        Garden.exception.starts(with: entry) && entry != Garden.exception ? [Garden.exception] : []
    }, action: { audience, question, entry in
        guard entry.isEmpty, audience == .surveyor else { return nil }
        return Proposition(role: .action, text: "Time the North gate to pond segment before comparing arrivals.",
                           sources: [Garden.north])
    })
}

/// A short-lived read boundary. The host builds it from the latest authorization state.
struct AuthorizedSource {
    let story: RecursiveStory
    let revision: Revision
    var denied: Set<StoryPath> = []
    var pending: [StoryPath: String] = [:]

    private func permitted(_ path: StoryPath) -> Bool {
        !denied.contains { path.starts(with: $0) }
    }

    func follow(_ link: Link) -> String? {
        guard link.revision == revision, permitted(link.path), pending[link.path] == nil,
              let node = try? story.at(link.path) else { return nil }
        return link.kind == .detail ? node.content : node.message
    }

    /// The budget counts proposition lines. Joint grounds form one indivisible line.
    func project(at entry: StoryPath = [], question: Question, audience: Audience, budget: Int,
                 current: Revision, policy: EditorialPolicy) -> Reading {
        guard current == revision, permitted(entry), !denied.contains(where: { $0.starts(with: entry) }),
              let root = try? story.at(entry) else { return .unavailable }
        if let gap = pending[entry] { return .open(gap) }
        if question == .arrival { return .open("Time both gate-to-pond routes before comparing arrivals.") }
        guard !root.message.isEmpty else { return .open("Supply a local answer.") }

        var lines = [Proposition(role: .answer, text: root.message, sources: [entry])]
        let args = root.arguments.indices.map { entry + [.argument($0 + 1)] }
        switch root.structure {
        case .leaf: break
        case .contrast:
            lines.append(Proposition(role: .contrast, text: root.arguments.map(\.message).joined(separator: " "),
                                     sources: args))
        case .support(let claim):
            let grounds = root.arguments.indices.filter { $0 != claim - 1 }
            lines.append(Proposition(role: .claim, text: root.arguments[claim - 1].message, sources: [args[claim - 1]]))
            lines.append(Proposition(role: .jointGrounds,
                                     text: grounds.map { root.arguments[$0].message }.joined(separator: " "),
                                     sources: grounds.map { args[$0] }))
        }
        if root.structure != .leaf {
            guard let reason = root.relations[0] else { return .open("Explain the relation.") }
            lines.append(Proposition(role: .rationale, text: reason.message, sources: [entry + [.relation(1)]]))
        }
        for path in policy.required(entry, root) {
            guard path.starts(with: entry), permitted(path), let note = try? story.at(path) else {
                return .unavailable
            }
            lines.append(Proposition(role: .exception, text: note.message, sources: [path]))
        }
        if let task = policy.action(audience, question, entry) { lines.append(task) }
        for path in lines.flatMap(\.sources) {
            guard permitted(path), let node = try? story.at(path) else { return .unavailable }
            if pending[path] != nil || node.message.isEmpty { return .open("Review a required input.") }
        }
        guard lines.count <= budget else { return .insufficientBudget(required: lines.count) }
        // Keep the original argument order and shared slot. Promote required caveats with
        // their exact origins, even when the intervening rationale has been condensed.
        var map: [StoryPath: StoryPath] = [[]: entry]
        do {
            let arguments = try root.arguments.enumerated().map { index, node in
                map[[.argument(index + 1)]] = args[index]
                return try RecursiveStory(message: node.message)
            }
            let slots = try root.relations.map { reason in
                map[[.relation(1)]] = entry + [.relation(1)]
                return try reason.map { try RecursiveStory(message: $0.message) }
            }
            var notes: [RecursiveStory.Adjunct] = []
            for line in lines where line.role == .exception || line.role == .action {
                guard line.sources.count == 1, let origin = line.sources.first else { return .unavailable }
                map[[.adjunct(notes.count + 1)]] = origin
                notes.append(try .init(role: line.role.rawValue, story: RecursiveStory(message: line.text)))
            }
            let cut = try RecursiveStory(title: root.title, message: root.message, structure: root.structure,
                                         arguments: arguments, relations: slots, adjuncts: notes)
            return .brief(Brief(revision: revision, entry: entry, question: question, structure: root.structure,
                                lines: lines, shortStory: cut, sourceMap: map))
        } catch { return .unavailable }
    }
}

extension Garden {
    public static func showBrief() throws {
        let source = AuthorizedSource(story: try routes(), revision: .initial)
        for reader: Audience in [.coordinator, .surveyor] {
            guard case let .brief(brief) = source.project(question: .shortest, audience: reader, budget: 6,
                                                         current: .initial, policy: .garden) else {
                throw ReviewError.unavailable
            }
            print(reader, brief.outline, brief.memo, separator: "\n")
            for (kind, path): (FollowUp, StoryPath) in [(.detail, north), (.rationale, [.relation(1)]),
                                                       (.defeater, exception)] {
                guard let link = brief.link(kind, to: path), let text = source.follow(link) else {
                    throw ReviewError.unavailable
                }
                print(kind, path, text)
            }
        }
    }
}
