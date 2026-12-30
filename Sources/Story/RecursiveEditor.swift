extension RecursiveStory {
    public func at(arguments path: [Int]) throws -> Self {
        try at(path.map(StoryStep.argument))
    }

    /// Direct children in reading order. An absent slot never shifts a later address.
    public var children: [(step: StoryStep, story: Self)] {
        var result: [(StoryStep, Self)] = []
        for (i, child) in arguments.enumerated() { result.append((.argument(i + 1), child)) }
        for (i, child) in relations.enumerated() {
            if let child { result.append((.relation(i + 1), child)) }
        }
        for (i, note) in adjuncts.enumerated() { result.append((.adjunct(i + 1), note.story)) }
        return result
    }

    public func visit(_ body: (StoryPath, Self) throws -> Void) rethrows {
        func walk(_ node: Self, _ path: StoryPath) throws {
            try body(path, node)
            for child in node.children { try walk(child.story, path + [child.step]) }
        }
        try walk(self, [])
    }
}

/// A history-local index. Edits return new snapshots and never publish partial changes.
public struct RecursiveEditor: Sendable {
    public final class Key: Hashable, Sendable {
        fileprivate init() {}
        public static func == (lhs: Key, rhs: Key) -> Bool { lhs === rhs }
        public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
    }

    public enum Argument: Sendable {
        case existing(Key)
        case insert(RecursiveStory)
    }

    public enum Failure: Error, Equatable {
        case unknownKey, outsideOwner, cycle, repeatedKey, lostClaim, danglingTarget, reviewRelation
    }

    public let story: RecursiveStory
    public let paths: [Key: StoryPath]
    private let keys: [StoryPath: Key]

    public init(_ story: RecursiveStory) { self.init(story, retaining: [:]) }

    private init(_ story: RecursiveStory, retaining known: [StoryPath: Key]) {
        var index = known
        story.visit { path, _ in
            if index[path] == nil { index[path] = Key() }
        }
        self.story = story
        self.keys = index
        self.paths = Dictionary(uniqueKeysWithValues: index.map { ($1, $0) })
    }

    public func key(at path: StoryPath) throws -> Key {
        guard let key = keys[path] else {
            _ = try story.at(path)
            throw Failure.unknownKey
        }
        return key
    }

    public func replacingArguments(of owner: Key, with order: [Argument], claim: Key? = nil) throws -> Self {
        guard let base = paths[owner] else { throw Failure.unknownKey }
        guard order.count < Story.maximumDecodingOccurrences else { throw Story.ValidationError.decodingSizeExceeded }
        let parent = try story.at(base)
        var positions: [Int: Int] = [:]
        var children: [RecursiveStory] = []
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

        var shape = parent.structure
        let explained = parent.relations.contains { $0 != nil }
        if case let .support(old) = shape {
            let previous = try key(at: base + [.argument(old)])
            let chosen = claim ?? previous
            if explained && (previous != chosen || positions.count != parent.arguments.count ||
                             positions.count != children.count) { throw Failure.reviewRelation }
            guard let path = paths[chosen], path.dropLast().elementsEqual(base),
                  case let .argument(index)? = path.last, let new = positions[index] else { throw Failure.lostClaim }
            shape = .support(claim: new)
        } else {
            guard claim == nil else { throw Failure.lostClaim }
            if explained && (positions[1] != 1 || positions[2] != 2) { throw Failure.reviewRelation }
        }
        return try edit(base, remap: { step in
            guard case let .argument(i) = step else { return step }
            return positions[i].map(StoryStep.argument)
        }) { value in
            value.arguments = children
            value.structure = shape
        }
    }

    /// Replace or detach the single rationale without altering the relation's endpoints.
    public func explaining(_ owner: Key, with reason: RecursiveStory?) throws -> Self {
        guard let path = paths[owner] else { throw Failure.unknownKey }
        guard try story.at(path).relations.count == 1 else { throw RecursiveStory.Failure.invalidStep(.relation(1)) }
        return try edit(path, remap: { $0 == .relation(1) ? nil : $0 }) { $0.relations = [reason] }
    }

    /// A wording edit keeps the occurrence. Its meaning still needs host review.
    public func settingMessage(_ message: String, at key: Key) throws -> Self {
        guard let path = paths[key] else { throw Failure.unknownKey }
        return try edit(path, remap: { $0 }) { $0.message = message }
    }

    private struct Parts {
        var message: String
        var structure: Story.Structure
        var arguments: [RecursiveStory]
        var relations: [RecursiveStory?]
        var notes: [RecursiveStory.Adjunct]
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
        func rebuild(_ node: RecursiveStory, _ path: StoryPath) throws -> RecursiveStory {
            var parts = Parts(message: node.message, structure: node.structure, arguments: node.arguments,
                              relations: node.relations, notes: node.adjuncts)
            if path == base {
                change(&parts)
            } else {
                let step = base[path.count]
                let child = try rebuild(node.at([step]), path + [step])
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
                return RecursiveStory.Adjunct(role: note.role, story: note.story,
                                              target: Array(new.dropFirst(path.count)))
            }
            return try RecursiveStory(title: node.title, message: parts.message, content: node.content,
                                      structure: parts.structure, arguments: parts.arguments,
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
