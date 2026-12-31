// Both recursive formats use the same paths and structural limits.
protocol StoryNote {
    var role: String { get }
    associatedtype Node
    var story: Node { get }
    var target: StoryPath? { get }
    init(role: String, story: Node, target: StoryPath?)
}

protocol StoryNode {
    associatedtype Adjunct: StoryNote where Adjunct.Node == Self
    var arguments: [Self] { get }
    var relations: [Self?] { get }
    var adjuncts: [Adjunct] { get }
    var bounds: StoryBounds { get }
    init(from decoder: any Decoder, depth: Int, budget: inout StoryBudget) throws
}

extension RecursiveStory: StoryNode {}
extension RecursiveStory.Adjunct: StoryNote {}

struct StoryBounds: Equatable, Sendable {
    let size: Int
    let height: Int

    init<Node: StoryNode>(_ arguments: [Node], _ relations: [Node?], _ adjuncts: [Node.Adjunct]) throws {
        var count = 1
        var depth = 0
        func include(_ child: Node) throws {
            count += child.bounds.size
            depth = max(depth, child.bounds.height + 1)
            guard count <= Story.maximumDecodingOccurrences else { throw Story.ValidationError.decodingSizeExceeded }
            guard depth <= Story.maximumDecodingDepth else { throw Story.ValidationError.decodingDepthExceeded }
        }
        for child in arguments { try include(child) }
        for case let child? in relations { try include(child) }
        for note in adjuncts { try include(note.story) }

        self.size = count
        self.height = depth
    }
}

struct StoryBudget {
    var remaining = Story.maximumDecodingOccurrences

    mutating func take(_ depth: Int) throws {
        guard depth <= Story.maximumDecodingDepth else { throw Story.ValidationError.decodingDepthExceeded }
        guard remaining > 0 else { throw Story.ValidationError.decodingSizeExceeded }
        remaining -= 1
    }
}

private enum BranchField: CodingKey {
    case arguments, relations, adjuncts, role, story, target
}

extension StoryNode {
    func validateTargets() throws {
        for note in adjuncts {
            guard let target = note.target else { continue }
            guard !target.isEmpty else { throw Story.ValidationError.emptyTarget }
            for case .adjunct in target { throw RecursiveStory.Failure.circularTarget }
            _ = try resolve(target)
        }
    }

    func resolve(_ path: StoryPath) throws -> Self {
        var node = self
        for step in path {
            switch step {
            case .argument(let i) where i > 0 && i <= node.arguments.count:
                node = node.arguments[i - 1]
            case .relation(let i) where i > 0 && i <= node.relations.count:
                guard let reason = node.relations[i - 1] else { throw RecursiveStory.Failure.absentExplanation(i) }
                node = reason
            case .adjunct(let i) where i > 0 && i <= node.adjuncts.count:
                node = node.adjuncts[i - 1].story
            default: throw RecursiveStory.Failure.invalidStep(step)
            }
        }
        return node
    }

    static func readBranches(_ decoder: any Decoder, depth: Int, budget: inout StoryBudget)
        throws -> ([Self], [Self?], [Adjunct]) {
        let c = try decoder.container(keyedBy: BranchField.self)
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
            let item = try asides.nestedContainer(keyedBy: BranchField.self)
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
        return (children, slots, notes)
    }
}
