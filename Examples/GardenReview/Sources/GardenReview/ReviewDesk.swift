import Story

struct Measurement: Equatable {
    let record: String
    let origin: String
    let value: Int
    let unit: String

    static let north = Measurement(record: "N", origin: "north survey", value: 3, unit: "km")
    static let south = Measurement(record: "S", origin: "pond survey", value: 5, unit: "km")
    static let minutes = Measurement(record: "T", origin: "clock", value: 3, unit: "min")
    static let replacement = Measurement(record: "R", origin: "pond survey", value: 3, unit: "km")
}

enum Change {
    case wording(StoryPath, String)
    case removeAccess
    case permission(Bool)
    case evidence(Measurement?)
    case question(Inquiry)
    case external(RecursiveStory)
    case caption(String)
    case undo
}

struct Suggestion {
    let revision: Revision
    let source: StoryPath
    let text: String
}

struct Archive {
    let revision: Revision
    let editor: RecursiveEditor
    let evidence: [StoryPath: Measurement]
    let inquiry: Inquiry
    let caption: String
}

/// The desk serializes changes. A cached line is usable only under its exact stamp.
struct ReviewDesk {
    private(set) var editor: RecursiveEditor
    private(set) var revision = Revision.initial
    private(set) var inquiry = Inquiry()
    private(set) var evidence = [Garden.north: Measurement.north, Garden.south: .south]
    private(set) var history: [Archive] = []
    private(set) var pending: [StoryPath: String] = [:]
    private(set) var reused: Set<StoryPath> = []
    private(set) var selection: Selection?
    private(set) var caption = "Garden map"
    private var accepted: [StoryPath: Draft] = [:]
    private var allowed = true
    private var cache: Brief?

    init() throws {
        editor = RecursiveEditor(try Garden.routes())
        var initial: [StoryPath: Draft] = [:]
        _ = try Garden.propose(editor.story, revision: .initial, inquiry: Inquiry()) { _, value in
            initial[value.entry] = value
        }
        accepted = initial
        selection = Selection(revision: .initial, path: Garden.north)
    }

    var sharedOrigin: Bool {
        guard let n = evidence[Garden.north], let s = evidence[Garden.south] else { return false }
        return n.origin == s.origin
    }

    private var source: AuthorizedSource {
        AuthorizedSource(story: editor.story, revision: revision,
                         denied: allowed ? [] : [Garden.north], pending: pending)
    }

    mutating func read() -> Reading {
        if let cache, cache.revision == revision { return .brief(cache) }
        let result = source.project(question: inquiry.question, audience: .coordinator, budget: 5,
                                    current: revision, policy: .garden)
        if case let .brief(brief) = result { cache = brief }
        return result
    }

    func follow(_ link: Link) -> String? {
        guard let detail = source.follow(link) else { return nil }
        if link.kind == .detail, let survey = evidence[link.path] {
            return "Gate to pond, record \(survey.record), \(survey.origin)."
        }
        return detail
    }

    func propose(log: (StoryPath) -> Void = { _ in }) throws -> Draft {
        try evaluate { path, _ in log(path) }
    }

    private func evaluate(_ record: (StoryPath, Draft) -> Void) throws -> Draft {
        guard allowed else { throw ReviewError.unavailable }
        guard let north = evidence[Garden.north], north.unit == "km", north.value == 3,
              evidence[Garden.south] == .south else { throw ReviewError.unresolved }
        let available = accepted.filter { reused.contains($0.key) }
        return try Garden.propose(editor.story, revision: revision, inquiry: inquiry, reuse: available) { input, draft in
            record(input.path, draft)
        }
    }

    private mutating func checkpoint(content: Bool) {
        history.append(Archive(revision: revision, editor: editor, evidence: evidence, inquiry: inquiry, caption: caption))
        revision = Revision(document: revision.document, number: revision.number + (content ? 1 : 0),
                            generation: revision.generation + (content ? 0 : 1))
        cache = nil
        selection = nil
    }

    // Input -> dependent occurrences. Include explicit targets even outside a note's subtree.
    static func dependencies(_ story: RecursiveStory) -> [StoryPath: Set<StoryPath>] {
        var users: [StoryPath: Set<StoryPath>] = [:]
        story.visit { owner, node in
            for (step, _) in node.children {
                let child = owner + [step]
                if case .adjunct(let i) = step {
                    let note = node.adjuncts[i - 1]
                    if let target = note.target {
                        users[owner + target, default: []].insert(child)
                        users[child, default: []].insert(owner + target)
                    }
                }
                users[child, default: []].insert(owner)
            }
            if case let .support(claim) = node.structure {
                users[owner, default: []].insert(owner + [.argument(claim)])
            }
        }
        return users
    }

    private mutating func invalidate(_ inputs: Set<StoryPath>, gap: String, previous: RecursiveEditor) {
        var users = Self.dependencies(previous.story)
        users.merge(Self.dependencies(editor.story)) { $0.union($1) }
        var queue = Array(inputs)
        var affected = inputs
        while let path = queue.popLast() {
            for user in users[path] ?? [] where affected.insert(user).inserted { queue.append(user) }
        }
        reused.removeAll()
        for (key, path) in editor.paths {
            if affected.contains(path) || previous.paths[key] != path {
                pending[path] = gap
            } else if pending[path] == nil {
                reused.insert(path)
            }
        }
    }

    // A prose suggestion is inert until the author submits it as a specific story edit.
    mutating func submit(_ suggestion: Suggestion) throws {
        guard suggestion.revision == revision else { throw ReviewError.stale }
        try update(.wording(suggestion.source, suggestion.text))
    }

    mutating func update(_ change: Change) throws {
        var next = self
        try next.stage(change)
        self = next
    }

    private mutating func stage(_ change: Change) throws {
        let previous = editor
        var changed: Set<StoryPath>
        var gap = "Review the changed garden argument."
        switch change {
        case .wording(let path, let text):
            checkpoint(content: true)
            editor = try previous.settingMessage(text, at: previous.key(at: path))
            changed = [path]
            if path == [.relation(1)] { gap = "Check whether distance supports this inference." }
        case .removeAccess:
            checkpoint(content: true)
            editor = try previous.explaining(previous.key(at: [.relation(1)]), with: nil)
            changed = [Garden.access, Garden.exception]
            gap = "Recover the bridge exception."
        case .permission(let granted):
            checkpoint(content: false)
            allowed = granted
            changed = [Garden.north]
            gap = "Recheck access to the North survey."
        case .evidence(let observation):
            checkpoint(content: false)
            evidence[Garden.north] = observation
            changed = [Garden.north]
            if let observation {
                gap = observation.unit == "km" ? "Review the new North survey." : "Supply kilometres for North."
            } else { gap = "Replace the withdrawn North distance." }
        case .question(let question):
            checkpoint(content: true)
            inquiry = question
            changed = [[]]
            gap = "Review the revised question."
        case .external(let imported):
            checkpoint(content: true)
            editor = RecursiveEditor(imported)
            evidence.removeAll()
            pending.removeAll()
            changed = Set(editor.paths.values)
            gap = "Bind and review the imported observations."
        case .caption(let text):
            checkpoint(content: true)
            caption = text
            changed = []
        case .undo:
            guard let prior = history.last else { throw ReviewError.unavailable }
            checkpoint(content: true)
            editor = prior.editor
            inquiry = prior.inquiry
            caption = prior.caption
            // Never undo a permission change or restore withdrawn evidence from history.
            changed = Set(editor.paths.values)
        }
        invalidate(changed, gap: gap, previous: previous)
    }

    mutating func approve(_ draft: Draft) throws {
        guard draft.revision == revision, draft.inquiry == inquiry else { throw ReviewError.stale }
        var reviewed = accepted.filter { reused.contains($0.key) }
        let expected = try evaluate { path, value in reviewed[path] = value }
        guard draft == expected, draft.entry.isEmpty else { throw ReviewError.unapproved }
        let next = try draft.adopting(in: editor, current: revision, question: inquiry, approved: true)
        checkpoint(content: true)
        editor = next
        accepted = reviewed
        pending.removeAll()
    }
}

extension Garden {
    public static func showReview() throws {
        var desk = try ReviewDesk()
        let suggestion = Suggestion(revision: desk.revision, source: [.relation(1)], text: "Shorter means faster.")
        let original = desk.editor.story.relations[0]
        try desk.submit(suggestion)
        print("Inference edit", desk.pending[[]] ?? "ready", "Both measurements reused",
              desk.reused.isSuperset(of: [north, south]))
        guard let original else { throw ReviewError.unavailable }
        try desk.update(.wording([.relation(1)], original.message))
        for observation: Measurement? in [nil, .minutes, .replacement] {
            try desk.update(.evidence(observation))
            print(desk.pending[[]] ?? "ready", "South retained", desk.reused.contains(south))
        }
        let draft = try desk.propose()
        try desk.approve(draft)
        print("Replacement approved. Shared survey origin", desk.sharedOrigin)
    }
}
