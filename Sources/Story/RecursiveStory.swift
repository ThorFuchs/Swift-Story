/// One-based local addresses. An empty path denotes the starting occurrence.
public enum StoryStep: Codable, Hashable, Sendable {
    case argument(Int)
    case relation(Int)
    case adjunct(Int)
}

public typealias StoryPath = [StoryStep]

/// Version 2. Every argument, explanation and aside uses the same value.
public struct RecursiveStory: Equatable, Sendable, Codable {
    public struct Adjunct: Equatable, Sendable, Encodable {
        public let role: String
        public let story: RecursiveStory
        /// nil applies to the owner. Explicit paths descend only through arguments and reasons.
        public let target: StoryPath?

        public init(role: String, story: RecursiveStory, target: StoryPath? = nil) {
            self.role = role
            self.story = story
            self.target = target
        }
    }

    public enum Failure: Error, Equatable, Sendable {
        case invalidStep(StoryStep)
        case absentExplanation(Int)
        case circularTarget
    }

    public static let formatVersion = 2
    public let title: String
    public let message: String
    public let content: String
    public let structure: Story.Structure
    public let arguments: [Self]
    public let relations: [Self?]
    public let adjuncts: [Adjunct]

    // Count occurrences even when equal values share storage.
    private let size: Int
    private let height: Int

    public init(title: String = "", message: String, content: String = "",
                structure: Story.Structure = .leaf, arguments: [Self] = [],
                relations: [Self?] = [], adjuncts: [Adjunct] = []) throws {
        try structure.validate(arguments: arguments.count, slots: relations.count)
        var count = 1
        var depth = 0
        func include(_ child: Self) throws {
            count += child.size
            depth = max(depth, child.height + 1)
            guard count <= Story.maximumDecodingOccurrences else { throw Story.ValidationError.decodingSizeExceeded }
            guard depth <= Story.maximumDecodingDepth else { throw Story.ValidationError.decodingDepthExceeded }
        }
        for child in arguments { try include(child) }
        for case let child? in relations { try include(child) }
        for note in adjuncts { try include(note.story) }

        self.size = count
        self.height = depth
        self.title = title
        self.message = message
        self.content = content
        self.structure = structure
        self.arguments = arguments
        self.relations = relations
        self.adjuncts = adjuncts
        for note in adjuncts {
            guard let target = note.target else { continue }
            guard !target.isEmpty else { throw Story.ValidationError.emptyTarget }
            for case .adjunct in target { throw Failure.circularTarget }
            _ = try at(target)
        }
    }

    public func at(_ path: StoryPath) throws -> Self {
        var node = self
        for step in path {
            switch step {
            case .argument(let i) where i > 0 && i <= node.arguments.count:
                node = node.arguments[i - 1]
            case .relation(let i) where i > 0 && i <= node.relations.count:
                guard let reason = node.relations[i - 1] else { throw Failure.absentExplanation(i) }
                node = reason
            case .adjunct(let i) where i > 0 && i <= node.adjuncts.count:
                node = node.adjuncts[i - 1].story
            default: throw Failure.invalidStep(step)
            }
        }
        return node
    }

    private struct Budget {
        var remaining = Story.maximumDecodingOccurrences

        mutating func take(_ depth: Int) throws {
            guard depth <= Story.maximumDecodingDepth else { throw Story.ValidationError.decodingDepthExceeded }
            guard remaining > 0 else { throw Story.ValidationError.decodingSizeExceeded }
            remaining -= 1
        }
    }

    /// Text becomes a message-only leaf. A missing slot stays missing.
    public init(lifting original: Story) throws {
        var budget = Budget()
        func leaf(_ text: String, _ depth: Int) throws -> RecursiveStory {
            try budget.take(depth)
            return try RecursiveStory(message: text)
        }
        func lift(_ node: Story, _ depth: Int) throws -> RecursiveStory {
            try budget.take(depth)
            var children: [RecursiveStory] = []
            var notes: [Adjunct] = []
            for child in node.arguments { children.append(try lift(child, depth + 1)) }
            let slots = try node.relations.map { try $0.map { try leaf($0, depth + 1) } }
            for note in node.adjuncts {
                notes.append(try Adjunct(role: note.role, story: leaf(note.text, depth + 1),
                                         target: note.target?.map(StoryStep.argument)))
            }
            return try RecursiveStory(title: node.title, message: node.message, content: node.content,
                                      structure: node.structure, arguments: children, relations: slots, adjuncts: notes)
        }
        self = try lift(original, 0)
    }

    private enum Field: CodingKey {
        case version, title, message, content, structure, arguments, relations, adjuncts
        case role, story, target
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Field.self)
        try c.encode(Self.formatVersion, forKey: .version)
        try c.encode(title, forKey: .title)
        try c.encode(message, forKey: .message)
        try c.encode(content, forKey: .content)
        try c.encode(structure, forKey: .structure)
        try c.encode(arguments, forKey: .arguments)
        try c.encode(relations, forKey: .relations)
        try c.encode(adjuncts, forKey: .adjuncts)
    }

    public init(from decoder: any Decoder) throws {
        var budget = Budget()
        try self.init(from: decoder, depth: 0, budget: &budget)
    }

    private init(from decoder: any Decoder, depth: Int, budget: inout Budget) throws {
        try budget.take(depth)
        let c = try decoder.container(keyedBy: Field.self)
        let version = try c.decode(Int.self, forKey: .version)
        guard version == Self.formatVersion else { throw Story.ValidationError.unsupportedVersion(version) }
        let shape = try c.decode(Story.Structure.self, forKey: .structure)
        var args = try c.nestedUnkeyedContainer(forKey: .arguments)
        var reasons = try c.nestedUnkeyedContainer(forKey: .relations)
        var asides = try c.nestedUnkeyedContainer(forKey: .adjuncts)
        var children: [Self] = []
        var slots: [Self?] = []
        var notes: [Adjunct] = []
        while !args.isAtEnd {
            children.append(try Self(from: args.superDecoder(), depth: depth + 1, budget: &budget))
        }
        while !reasons.isAtEnd {
            guard slots.isEmpty else { throw Story.ValidationError.invalidRelationCount }
            if try reasons.decodeNil() {
                slots.append(nil)
            } else {
                slots.append(try Self(from: reasons.superDecoder(), depth: depth + 1, budget: &budget))
            }
        }
        while !asides.isAtEnd {
            let item = try asides.nestedContainer(keyedBy: Field.self)
            let story = try Self(from: item.superDecoder(forKey: .story), depth: depth + 1, budget: &budget)
            var target: StoryPath?
            if item.contains(.target), try !item.decodeNil(forKey: .target) {
                var parts = try item.nestedUnkeyedContainer(forKey: .target)
                var path: StoryPath = []
                while !parts.isAtEnd {
                    guard path.count < Story.maximumDecodingDepth else {
                        throw Story.ValidationError.decodingDepthExceeded
                    }
                    path.append(try parts.decode(StoryStep.self))
                }
                target = path
            }
            notes.append(try Adjunct(role: item.decode(String.self, forKey: .role), story: story, target: target))
        }
        try self.init(title: c.decode(String.self, forKey: .title),
                      message: c.decode(String.self, forKey: .message),
                      content: c.decode(String.self, forKey: .content), structure: shape,
                      arguments: children, relations: slots, adjuncts: notes)
    }
}
