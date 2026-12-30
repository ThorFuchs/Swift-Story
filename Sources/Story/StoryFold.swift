public enum StoryRole: Equatable, Sendable {
    case argument(Int)
    case claim
    case ground
    case rationale(slot: Int)
    /// Absolute target, including the owner for a note without an explicit target.
    case adjunct(role: String, target: StoryPath)
}

public struct FoldChild<Output> {
    public let path: StoryPath
    public let role: StoryRole
    public let result: Output
}

public struct FoldInput<Context, Output> {
    public let path: StoryPath
    public let story: RecursiveStory
    public let context: Context
    public let children: [FoldChild<Output>]
    public let missingSlots: [Int]
    /// Absolute paths chosen by the caller, including mandatory descendants.
    public let mandatory: [StoryPath]
}

extension RecursiveStory {
    /// Evaluate only the requested subtree. Context flows down, results flow up.
    public func fold<Context, Output>(
        at entry: StoryPath = [], context: Context,
        refine: (Context, StoryPath, StoryRole) throws -> Context = { context, _, _ in context },
        mandatory: (StoryPath, Self) throws -> Bool = { _, _ in false },
        reduce: (FoldInput<Context, Output>) throws -> Output
    ) throws -> Output {
        func evaluate(_ node: Self, _ path: StoryPath, _ context: Context) throws -> (Output, [StoryPath]) {
            var results: [FoldChild<Output>] = []
            var required: [StoryPath] = []
            for (step, child) in node.children {
                let role: StoryRole
                switch step {
                case .argument(let i):
                    if case let .support(claim) = node.structure {
                        role = i == claim ? .claim : .ground
                    } else { role = .argument(i) }
                case .relation(let i): role = .rationale(slot: i)
                case .adjunct(let i):
                    let note = node.adjuncts[i - 1]
                    role = .adjunct(role: note.role, target: path + (note.target ?? []))
                }
                let address = path + [step]
                let (result, caveats) = try evaluate(child, address, refine(context, address, role))
                results.append(FoldChild(path: address, role: role, result: result))
                required.append(contentsOf: caveats)
            }
            if try mandatory(path, node) { required.append(path) }
            let missing = node.relations.indices.compactMap { node.relations[$0] == nil ? $0 + 1 : nil }
            let input = FoldInput(path: path, story: node, context: context, children: results,
                                  missingSlots: missing, mandatory: required)
            return (try reduce(input), required)
        }
        return try evaluate(at(entry), entry, context).0
    }
}
