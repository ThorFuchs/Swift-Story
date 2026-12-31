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
    let bounds: StoryBounds

    public init(title: String = "", message: String, content: String = "",
                structure: Story.Structure = .leaf, arguments: [Self] = [],
                relations: [Self?] = [], adjuncts: [Adjunct] = []) throws {
        try structure.validate(arguments: arguments.count, slots: relations.count)
        bounds = try StoryBounds(arguments, relations, adjuncts)
        self.title = title
        self.message = message
        self.content = content
        self.structure = structure
        self.arguments = arguments
        self.relations = relations
        self.adjuncts = adjuncts
        try validateTargets()
    }

    public func at(_ path: StoryPath) throws -> Self { try resolve(path) }

    /// Text becomes a message-only leaf. A missing slot stays missing.
    public init(lifting original: Story) throws {
        var budget = StoryBudget()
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
        var budget = StoryBudget()
        try self.init(from: decoder, depth: 0, budget: &budget)
    }

    init(from decoder: any Decoder, depth: Int, budget: inout StoryBudget) throws {
        try budget.take(depth)
        let c = try decoder.container(keyedBy: Field.self)
        let version = try c.decode(Int.self, forKey: .version)
        guard version == Self.formatVersion else { throw Story.ValidationError.unsupportedVersion(version) }
        let shape = try c.decode(Story.Structure.self, forKey: .structure)
        let (children, slots, notes) = try Self.readBranches(decoder, depth: depth, budget: &budget)
        try self.init(title: c.decode(String.self, forKey: .title),
                      message: c.decode(String.self, forKey: .message),
                      content: c.decode(String.self, forKey: .content), structure: shape,
                      arguments: children, relations: slots, adjuncts: notes)
    }
}
