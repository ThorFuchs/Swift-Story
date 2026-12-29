/// An immutable editing snapshot. Keep the returned snapshot to continue editing.
public struct StoryEditor: Sendable {
    /// Opaque identity shared by snapshots that retain this occurrence.
    public final class Key: Hashable, Sendable {
        fileprivate init() {}
        public static func == (lhs: Key, rhs: Key) -> Bool { lhs === rhs }
        public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
    }

    public enum Argument: Sendable {
        case existing(Key)
        case insert(Story)
    }

    public enum EditError: Error, Equatable, Sendable {
        case unknownKey
        case repeatedKey
        case cycle
        case outsideOwner
        case removedClaim
        case danglingTarget
    }

    public let story: Story
    /// Absolute one-based paths, including the root at []. Removed keys are absent.
    public let paths: [Key: [Int]]
    private let keys: [[Int]: Key]

    public init(_ story: Story) {
        var keys: [[Int]: Key] = [:]
        Self.index(story, at: [], into: &keys)
        self.init(story: story, keys: keys)
    }

    private init(story: Story, keys: [[Int]: Key]) {
        self.story = story
        self.keys = keys
        self.paths = Dictionary(uniqueKeysWithValues: keys.map { ($1, $0) })
    }

    private static func index(_ story: Story, at path: [Int], into keys: inout [[Int]: Key]) {
        var pending = [(story, path)]
        while let (node, prefix) = pending.popLast() {
            keys[prefix] = Key()
            for (offset, child) in node.arguments.enumerated() {
                pending.append((child, prefix + [offset + 1]))
            }
        }
    }

    public func key(at path: [Int]) throws -> Key {
        guard let key = keys[path] else { throw Story.ValidationError.invalidPath(path) }
        return key
    }

    /// Replace one owner's direct arguments atomically. Omission removes a branch.
    /// Existing arguments must be distinct direct children. Inserts get fresh keys throughout.
    public func replacingArguments(of owner: Key, with order: [Argument]) throws -> StoryEditor {
        guard let base = paths[owner] else { throw EditError.unknownKey }
        guard order.count < Story.maximumDecodingOccurrences else {
            throw Story.ValidationError.decodingSizeExceeded
        }
        let parent = try story.at(base)
        var positions: [Int: Int] = [:]
        var children: [Story] = []
        var newKeys: [[Int]: Key] = [:]
        for (offset, argument) in order.enumerated() {
            let position = offset + 1
            switch argument {
            case .existing(let key):
                guard let path = paths[key] else { throw EditError.unknownKey }
                guard !base.starts(with: path) else { throw EditError.cycle }
                guard let old = path.last, path.dropLast().elementsEqual(base) else {
                    throw EditError.outsideOwner
                }
                guard positions[old] == nil else { throw EditError.repeatedKey }
                positions[old] = position
                children.append(parent.arguments[old - 1])
            case .insert(let child):
                children.append(child)
            }
        }

        // Only the component immediately below the edited owner can change.
        func remap(_ path: [Int]) -> [Int]? {
            guard path.count > base.count, path.starts(with: base) else { return path }
            guard let position = positions[path[base.count]] else { return nil }
            var result = path
            result[base.count] = position
            return result
        }
        for (path, key) in keys {
            if let updated = remap(path) { newKeys[updated] = key }
        }

        var structure = parent.structure
        if case .support(let claim) = structure {
            guard let position = positions[claim] else { throw EditError.removedClaim }
            structure = .support(claim: position)
        }

        // Rebuild just the owner and its ancestors. Each note is relative to its own node.
        var prefix = base
        var node = parent
        while true {
            let notes = try node.adjuncts.map { note in
                guard let target = note.target else { return note }
                guard let path = remap(prefix + target) else { throw EditError.danglingTarget }
                return Story.Adjunct(role: note.role, text: note.text,
                                     target: Array(path.dropFirst(prefix.count)))
            }
            let rebuilt = try Story(
                title: node.title, message: node.message, content: node.content,
                structure: structure, arguments: children, relations: node.relations, adjuncts: notes
            )
            guard let position = prefix.popLast() else {
                // Validate the entire candidate before indexing any inserted branches.
                try rebuilt.validateDecodingLimits()
                for (offset, argument) in order.enumerated() {
                    if case .insert(let child) = argument {
                        Self.index(child, at: base + [offset + 1], into: &newKeys)
                    }
                }
                return StoryEditor(story: rebuilt, keys: newKeys)
            }
            node = try story.at(prefix)
            structure = node.structure
            children = node.arguments
            children[position - 1] = rebuilt
        }
    }
}
