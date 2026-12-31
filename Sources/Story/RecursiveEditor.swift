extension RecursiveStory {
    public func at(arguments path: [Int]) throws -> Self {
        try at(path.map(StoryStep.argument))
    }

    public var children: [(step: StoryStep, story: Self)] { branches }

    public func visit(_ body: (StoryPath, Self) throws -> Void) rethrows {
        try walkOccurrences(body)
    }
}

/// A history-local index. Edits return new snapshots and never publish partial changes.
public struct RecursiveEditor: Sendable {
    public final class Key: Hashable, Sendable {
        fileprivate init() {}
        public static func == (lhs: Key, rhs: Key) -> Bool { lhs === rhs }
        public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
    }

    public enum Failure: Error, Equatable {
        case unknownKey, outsideOwner, cycle, repeatedKey, lostClaim, danglingTarget, reviewRelation
    }

    public typealias Argument = StoryArgument<RecursiveStory>

    private let state: Editing<RecursiveStory>
    public var story: RecursiveStory { state.story }
    public var paths: [Key: StoryPath] { state.paths }

    public init(_ story: RecursiveStory) { state = Editing(story) }
    private init(_ state: Editing<RecursiveStory>) { self.state = state }

    public func key(at path: StoryPath) throws -> Key { try state.key(at: path) }

    public func replacingArguments(of owner: Key, with order: [Argument], claim: Key? = nil) throws -> Self {
        try Self(state.replacingArguments(of: owner, with: order, claim: claim))
    }

    public func explaining(_ owner: Key, with reason: RecursiveStory?) throws -> Self {
        try Self(state.explaining(owner, with: reason))
    }

    public func settingMessage(_ message: String, at key: Key) throws -> Self {
        try Self(state.changeText(at: key) { $0 = message })
    }
}

extension StoryV3 {
    public var children: [(step: StoryStep, story: Self)] { branches }

    public func visit(_ body: (StoryPath, Self) throws -> Void) rethrows {
        try walkOccurrences(body)
    }
}

/// Keep whole snapshots for undo. Keys have no meaning in a newly opened editor.
public struct StoryV3Editor: Sendable {
    public typealias Key = RecursiveEditor.Key
    public typealias Failure = RecursiveEditor.Failure
    public typealias Argument = StoryArgument<StoryV3>

    private let state: Editing<StoryV3>
    public var story: StoryV3 { state.story }
    public var paths: [Key: StoryPath] { state.paths }

    public init(_ story: StoryV3) { state = Editing(story) }
    private init(_ state: Editing<StoryV3>) { self.state = state }

    public func key(at path: StoryPath) throws -> Key { try state.key(at: path) }

    public func replacingArguments(of owner: Key, with order: [Argument], claim: Key? = nil) throws -> Self {
        try Self(state.replacingArguments(of: owner, with: order, claim: claim))
    }

    public func explaining(_ owner: Key, with reason: StoryV3?) throws -> Self {
        try Self(state.explaining(owner, with: reason))
    }

    /// A question-only edit retains the answer. The host decides when to reopen it.
    public func settingQuestion(_ question: String?, at key: Key) throws -> Self {
        try Self(state.changeText(at: key) { $0.question = question })
    }

    public func settingAnswer(_ answer: String?, at key: Key) throws -> Self {
        try Self(state.changeText(at: key) { $0.answer = answer })
    }
}

public enum StoryArgument<Node: Sendable>: Sendable {
    case existing(RecursiveEditor.Key)
    case insert(Node)
}

extension StoryNode {
    /// Direct children in reading order. An absent slot never shifts a later address.
    var branches: [(step: StoryStep, story: Self)] {
        var result: [(StoryStep, Self)] = []
        for (i, child) in arguments.enumerated() { result.append((.argument(i + 1), child)) }
        for (i, child) in relations.enumerated() {
            if let child { result.append((.relation(i + 1), child)) }
        }
        for (i, note) in adjuncts.enumerated() { result.append((.adjunct(i + 1), note.story)) }
        return result
    }

    func walkOccurrences(_ body: (StoryPath, Self) throws -> Void) rethrows {
        func walk(_ node: Self, _ path: StoryPath) throws {
            try body(path, node)
            for child in node.branches { try walk(child.story, path + [child.step]) }
        }
        try walk(self, [])
    }
}

private protocol Editable: StoryNode, Sendable {
    associatedtype Text
    var text: Text { get }
    var selectedClaim: Int? { get }
    var ordered: Bool { get }
    func rebuilt(text: Text, claim: Int?, arguments: [Self], relations: [Self?], adjuncts: [Adjunct]) throws -> Self
}

extension RecursiveStory: Editable {
    fileprivate var text: String { message }
    fileprivate var selectedClaim: Int? {
        if case .support(let claim) = structure { return claim }
        return nil
    }
    fileprivate var ordered: Bool { structure == .contrast }

    fileprivate func rebuilt(text: String, claim: Int?, arguments: [Self], relations: [Self?],
                             adjuncts: [Adjunct]) throws -> Self {
        try Self(title: title, message: text, content: content, structure: claim.map { .support(claim: $0) } ?? structure,
                 arguments: arguments, relations: relations, adjuncts: adjuncts)
    }
}

extension StoryV3: Editable {
    fileprivate typealias Text = (question: String?, answer: String?)
    fileprivate var text: Text { (question, answer) }
    fileprivate var selectedClaim: Int? {
        if case .support(let claim) = structure { return claim }
        return nil
    }
    fileprivate var ordered: Bool { structure == .contrast }

    fileprivate func rebuilt(text: Text, claim: Int?, arguments: [Self], relations: [Self?],
                             adjuncts: [Adjunct]) throws -> Self {
        try Self(title: title, question: text.question, answer: text.answer, content: content,
                 structure: claim.map { .support(claim: $0) } ?? structure,
                 arguments: arguments, relations: relations, adjuncts: adjuncts)
    }
}

private struct Editing<Node: Editable>: Sendable {
    typealias Key = RecursiveEditor.Key
    typealias Failure = RecursiveEditor.Failure
    typealias Argument = StoryArgument<Node>

    let story: Node
    let paths: [Key: StoryPath]
    private let keys: [StoryPath: Key]

    init(_ story: Node) { self.init(story, retaining: [:]) }

    private init(_ story: Node, retaining known: [StoryPath: Key]) {
        var index = known
        story.walkOccurrences { path, _ in
            if index[path] == nil { index[path] = Key() }
        }
        self.story = story
        self.keys = index
        self.paths = Dictionary(uniqueKeysWithValues: index.map { ($1, $0) })
    }

    func key(at path: StoryPath) throws -> Key {
        guard let key = keys[path] else {
            _ = try story.resolve(path)
            throw Failure.unknownKey
        }
        return key
    }

    func replacingArguments(of owner: Key, with order: [Argument], claim: Key? = nil) throws -> Self {
        guard let base = paths[owner] else { throw Failure.unknownKey }
        guard order.count < Story.maximumDecodingOccurrences else { throw Story.ValidationError.decodingSizeExceeded }
        let parent = try story.resolve(base)
        var positions: [Int: Int] = [:]
        var children: [Node] = []
        for item in order {
            switch item {
            case .insert(let child): children.append(child)
            case .existing(let key):
                guard let path = paths[key] else { throw Failure.unknownKey }
                guard !base.starts(with: path) else { throw Failure.cycle }
                guard path.dropLast().elementsEqual(base), case let .argument(old)? = path.last else {
                    throw Failure.outsideOwner
                }
                guard positions[old] == nil else { throw Failure.repeatedKey }
                positions[old] = children.count + 1
                children.append(parent.arguments[old - 1])
            }
        }

        var selected = parent.selectedClaim
        let explained = parent.relations.contains { $0 != nil }
        if explained && (positions.count != parent.arguments.count || positions.count != children.count) {
            throw Failure.reviewRelation
        }
        if let old = selected {
            let previous = try key(at: base + [.argument(old)])
            let chosen = claim ?? previous
            if explained && previous != chosen { throw Failure.reviewRelation }
            guard let path = paths[chosen], path.dropLast().elementsEqual(base),
                  case let .argument(index)? = path.last, let new = positions[index] else { throw Failure.lostClaim }
            selected = new
        } else {
            guard claim == nil else { throw Failure.lostClaim }
            if explained && parent.ordered && (positions[1] != 1 || positions[2] != 2) { throw Failure.reviewRelation }
        }
        return try edit(base, remap: { step in
            guard case let .argument(i) = step else { return step }
            return positions[i].map(StoryStep.argument)
        }) { value in
            value.arguments = children
            value.claim = selected
        }
    }

    /// Replace or detach the single rationale without altering the relation's endpoints.
    func explaining(_ owner: Key, with reason: Node?) throws -> Self {
        guard let path = paths[owner] else { throw Failure.unknownKey }
        guard try story.resolve(path).relations.count == 1 else { throw RecursiveStory.Failure.invalidStep(.relation(1)) }
        return try edit(path, remap: { $0 == .relation(1) ? nil : $0 }) { $0.relations = [reason] }
    }

    func changeText(at key: Key, _ change: (inout Node.Text) -> Void) throws -> Self {
        guard let path = paths[key] else { throw Failure.unknownKey }
        return try edit(path, remap: { $0 }) { change(&$0.text) }
    }

    private struct Parts {
        var text: Node.Text
        var claim: Int?
        var arguments: [Node]
        var relations: [Node?]
        var notes: [Node.Adjunct]
    }

    // Only the step immediately beneath the edited owner can change. Apply the same
    // transform to the index and to every surviving reference along the spine.
    private func edit(_ base: StoryPath, remap: (StoryStep) -> StoryStep?,
                      change: (inout Parts) -> Void) throws -> Self {
        func translate(_ path: StoryPath) -> StoryPath? {
            guard path.count > base.count, path.starts(with: base) else { return path }
            guard let step = remap(path[base.count]) else { return nil }
            var result = path
            result[base.count] = step
            return result
        }
        func rebuild(_ node: Node, _ path: StoryPath) throws -> Node {
            var parts = Parts(text: node.text, claim: node.selectedClaim, arguments: node.arguments,
                              relations: node.relations, notes: node.adjuncts)
            if path == base {
                change(&parts)
            } else {
                let step = base[path.count]
                let child = try rebuild(node.resolve([step]), path + [step])
                switch step {
                case .argument(let i): parts.arguments[i - 1] = child
                case .relation(let i): parts.relations[i - 1] = child
                case .adjunct(let i):
                    let note = parts.notes[i - 1]
                    parts.notes[i - 1] = .init(role: note.role, story: child, target: note.target)
                }
            }
            let notes = try parts.notes.map { note in
                guard let target = note.target else { return note }
                guard let new = translate(path + target) else { throw Failure.danglingTarget }
                return Node.Adjunct(role: note.role, story: note.story,
                                              target: Array(new.dropFirst(path.count)))
            }
            return try node.rebuilt(text: parts.text, claim: parts.claim, arguments: parts.arguments,
                                    relations: parts.relations, adjuncts: notes)
        }
        let candidate = try rebuild(story, [])
        var retained: [StoryPath: Key] = [:]
        for (key, path) in paths {
            if let new = translate(path) { retained[new] = key }
        }
        return Self(candidate, retaining: retained)
    }
}
