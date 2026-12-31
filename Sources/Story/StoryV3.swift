/// A question and a scalar answer at each occurrence, including explanations.
public struct StoryV3: Equatable, Sendable, Codable {
    public enum Structure: Equatable, Sendable, Codable {
        case leaf
        case contrast
        /// All other arguments jointly support the selected child.
        case support(claim: Int)
        /// All arguments jointly support this node's answer.
        case ownerSupport

        init(_ original: Story.Structure) {
            switch original {
            case .leaf: self = .leaf
            case .contrast: self = .contrast
            case .support(let claim): self = .support(claim: claim)
            }
        }

        func validate(arguments: Int, slots: Int) throws {
            let legacy: Story.Structure
            switch self {
            case .leaf: legacy = .leaf
            case .contrast: legacy = .contrast
            case .support(let claim): legacy = .support(claim: claim)
            case .ownerSupport:
                guard arguments >= 2 else { throw Story.ValidationError.invalidArity }
                guard slots == 1 else { throw Story.ValidationError.invalidRelationCount }
                return
            }
            try legacy.validate(arguments: arguments, slots: slots)
        }
    }

    public struct Adjunct: Equatable, Sendable, Encodable {
        public let role: String
        public let story: StoryV3
        public let target: StoryPath?

        public init(role: String, story: StoryV3, target: StoryPath? = nil) {
            self.role = role
            self.story = story
            self.target = target
        }
    }

    public static let formatVersion = 3
    public let title: String
    public let question: String?
    /// nil means open. An empty string is present text.
    public let answer: String?
    public let content: String?
    public let structure: Structure
    public let arguments: [Self]
    public let relations: [Self?]
    public let adjuncts: [Adjunct]
    let bounds: StoryBounds

    public init(title: String = "", question: String? = nil, answer: String?, content: String? = nil,
                structure: Structure = .leaf, arguments: [Self] = [], relations: [Self?] = [],
                adjuncts: [Adjunct] = []) throws {
        try structure.validate(arguments: arguments.count, slots: relations.count)
        bounds = try StoryBounds(arguments, relations, adjuncts)
        self.title = title
        self.question = question
        self.answer = answer
        self.content = content
        self.structure = structure
        self.arguments = arguments
        self.relations = relations
        self.adjuncts = adjuncts
        try validateTargets()
    }

    public func at(_ path: StoryPath) throws -> Self { try resolve(path) }

    /// Use the v2 lift for the checked conversion of text slots and integer targets.
    public init(lifting original: Story) throws {
        try self.init(lifting: RecursiveStory(lifting: original))
    }

    public init(lifting original: RecursiveStory) throws {
        try self.init(title: original.title, answer: original.message, content: original.content,
                      structure: Structure(original.structure),
                      arguments: original.arguments.map(Self.init(lifting:)),
                      relations: original.relations.map { try $0.map(Self.init(lifting:)) },
                      adjuncts: original.adjuncts.map {
                          try Adjunct(role: $0.role, story: Self(lifting: $0.story), target: $0.target)
                      })
    }

    private enum Field: CodingKey {
        case version, title, question, answer, content, structure, arguments, relations, adjuncts
        case message
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Field.self)
        try c.encode(Self.formatVersion, forKey: .version)
        try c.encode(title, forKey: .title)
        try c.encodeIfPresent(question, forKey: .question)
        try c.encode(answer, forKey: .answer)
        try c.encodeIfPresent(content, forKey: .content)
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
        guard !c.contains(.message) else {
            throw DecodingError.dataCorruptedError(forKey: .message, in: c, debugDescription: "Unexpected legacy message")
        }
        let answer = try c.decode(String?.self, forKey: .answer)
        let shape = try c.decode(Structure.self, forKey: .structure)
        let (children, slots, notes) = try Self.readBranches(decoder, depth: depth, budget: &budget)
        try self.init(title: c.decode(String.self, forKey: .title),
                      question: c.decodeIfPresent(String.self, forKey: .question), answer: answer,
                      content: c.decodeIfPresent(String.self, forKey: .content), structure: shape,
                      arguments: children, relations: slots, adjuncts: notes)
    }
}

extension StoryV3: StoryNode {}
extension StoryV3.Adjunct: StoryNote {}
