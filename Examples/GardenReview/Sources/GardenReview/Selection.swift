import Story

struct Revision: Hashable {
    let document: String
    let number: Int
    let generation: Int

    static let initial = Revision(document: "garden", number: 1, generation: 1)
}

struct Selection {
    let revision: Revision
    let path: StoryPath

    func reopen(in editor: RecursiveEditor, loaded: Revision?) throws -> RecursiveEditor.Key? {
        guard loaded == revision else { return nil }
        return try editor.key(at: path)
    }
}

extension Garden {
    public static func checkEditing() throws {
        let garden = RecursiveEditor(try routes())
        let reason = try garden.key(at: [.relation(1)])
        let exception = try garden.key(at: [.relation(1), .relation(1), .adjunct(1)])
        let revised = try garden.settingMessage("Avoid North during a bridge closure.", at: exception)
        precondition(revised.paths[reason] == [.relation(1)])
        let interior = try revised.story.at([.relation(1)])
        print(interior.message, try interior.at([.relation(1)]).message,
              try interior.at([.relation(1), .adjunct(1)]).message)

        let sign = try RecursiveStory(message: "Gate sign checked.")
        let pair = try RecursiveStory(message: "Signs", structure: .contrast, arguments: [sign, sign],
                                      relations: [nil], adjuncts: [.init(role: "check", story: sign, target: [.argument(2)])])
        let source = RecursiveEditor(pair)
        let a = try source.key(at: [.argument(1)])
        let b = try source.key(at: [.argument(2)])
        let edit = try source.replacingArguments(of: source.key(at: []), with: [.existing(b), .existing(a)])
        guard let path = edit.paths[b] else { fatalError("Missing sign") }
        precondition(path == [.argument(1)] && edit.story.adjuncts[0].target == path)
        let saved = Selection(revision: .initial, path: path)
        let opened = RecursiveEditor(edit.story)
        let current = try saved.reopen(in: opened, loaded: .initial)
        precondition(current != nil && current != b && opened.paths[b] == nil)
        for id in [nil, Revision(document: "other", number: 1, generation: 1),
                   Revision(document: "garden", number: 2, generation: 1)] {
            let stale = try saved.reopen(in: opened, loaded: id)
            precondition(stale == nil)
        }
    }
}
