/// An immutable narrative. Every position is local to the value containing it.
public struct Story: Codable, Equatable, Sendable {
    /// Describes how the author relates the immediate arguments.
    public enum Structure: Codable, Equatable, Sendable {
        case leaf
        case contrast
        case support(claim: Int)
    }

    /// A note about its owner, or a descendant selected by a one-based path.
    public struct Adjunct: Codable, Equatable, Sendable {
        public let role: String
        public let text: String
        public let target: [Int]?

        public init(role: String, text: String, target: [Int]? = nil) {
            self.role = role
            self.text = text
            self.target = target
        }
    }

    public enum ValidationError: Error, Equatable, Sendable {
        case invalidArity
        case invalidClaim(Int)
        case invalidRelationCount
        case emptyTarget
        case invalidPath([Int])
        case unsupportedVersion(Int)
        case decodingDepthExceeded
        case decodingSizeExceeded
    }

    public let title: String
    public let message: String
    public let content: String
    public let structure: Structure
    public let arguments: [Story]
    /// One slot per rhetorical relation. A nil slot omits its explanation.
    public let relations: [String?]
    public let adjuncts: [Adjunct]

    public init(
        title: String, message: String, content: String,
        structure: Structure = .leaf, arguments: [Story] = [],
        relations: [String?] = [], adjuncts: [Adjunct] = []
    ) throws {
        try structure.validate(arguments: arguments.count, slots: relations.count)

        self.title = title
        self.message = message
        self.content = content
        self.structure = structure
        self.arguments = arguments
        self.relations = relations
        self.adjuncts = adjuncts
        for note in adjuncts {
            if let path = note.target {
                guard !path.isEmpty else { throw ValidationError.emptyTarget }
                _ = try at(path)
            }
        }
    }

    /// Returns this occurrence for an empty path. Each component selects a direct argument.
    public func at(_ path: [Int]) throws -> Story {
        var current = self
        for position in path {
            guard position > 0, position <= current.arguments.count else {
                throw ValidationError.invalidPath(path)
            }
            current = current.arguments[position - 1]
        }
        return current
    }

    public static let formatVersion = 1
    /// Maximum number of argument steps from a decoded root.
    public static let maximumDecodingDepth = 64
    /// Maximum number of decoded occurrences, including the root.
    public static let maximumDecodingOccurrences = 4096

    /// Check whether this in-memory tree fits the v1 decoder's structural limits.
    public func validateDecodingLimits() throws {
        var remaining = Self.maximumDecodingOccurrences
        func visit(_ node: Story, depth: Int) throws {
            try Self.consumeOccurrence(depth: depth, remaining: &remaining)
            for child in node.arguments {
                try visit(child, depth: depth + 1)
            }
        }
        try visit(self, depth: 0)
    }

    private static func consumeOccurrence(depth: Int, remaining: inout Int) throws {
        guard depth <= maximumDecodingDepth else { throw ValidationError.decodingDepthExceeded }
        guard remaining > 0 else { throw ValidationError.decodingSizeExceeded }
        remaining -= 1
    }

    private enum CodingKeys: String, CodingKey {
        case version, title, message, content, structure, arguments, relations, adjuncts
    }

    public init(from decoder: any Decoder) throws {
        var remaining = Self.maximumDecodingOccurrences
        try self.init(from: decoder, depth: 0, remaining: &remaining)
    }

    private init(from decoder: any Decoder, depth: Int, remaining: inout Int) throws {
        try Self.consumeOccurrence(depth: depth, remaining: &remaining)
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let version = try c.decode(Int.self, forKey: .version)
        guard version == Self.formatVersion else {
            throw ValidationError.unsupportedVersion(version)
        }
        // Share one budget across siblings, even when the decoder omits the array count.
        var children = try c.nestedUnkeyedContainer(forKey: .arguments)
        if let count = children.count, count > remaining {
            throw ValidationError.decodingSizeExceeded
        }
        var arguments: [Story] = []
        while !children.isAtEnd {
            arguments.append(try Story(from: children.superDecoder(), depth: depth + 1,
                                       remaining: &remaining))
        }
        try self.init(
            title: c.decode(String.self, forKey: .title),
            message: c.decode(String.self, forKey: .message),
            content: c.decode(String.self, forKey: .content),
            structure: c.decode(Structure.self, forKey: .structure),
            arguments: arguments,
            relations: c.decode([String?].self, forKey: .relations),
            adjuncts: c.decode([Adjunct].self, forKey: .adjuncts)
        )
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(Self.formatVersion, forKey: .version)
        try c.encode(title, forKey: .title)
        try c.encode(message, forKey: .message)
        try c.encode(content, forKey: .content)
        try c.encode(structure, forKey: .structure)
        try c.encode(arguments, forKey: .arguments)
        try c.encode(relations, forKey: .relations)
        try c.encode(adjuncts, forKey: .adjuncts)
    }
}

extension Story.Structure {
    func validate(arguments: Int, slots: Int) throws {
        switch self {
        case .leaf:
            guard arguments == 0 else { throw Story.ValidationError.invalidArity }
        case .contrast:
            guard arguments == 2 else { throw Story.ValidationError.invalidArity }
        case .support(let claim):
            guard arguments >= 2 else { throw Story.ValidationError.invalidArity }
            guard claim > 0, claim <= arguments else {
                throw Story.ValidationError.invalidClaim(claim)
            }
        }
        guard slots == (self == .leaf ? 0 : 1) else {
            throw Story.ValidationError.invalidRelationCount
        }
    }
}
