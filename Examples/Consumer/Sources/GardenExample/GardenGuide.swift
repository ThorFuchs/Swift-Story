import Story

// Only the host knows which immutable snapshot a set of paths belongs to.
struct Snapshot: Equatable {
    let document: String
    let revision: UInt64

    var next: Snapshot { Snapshot(document: document, revision: revision + 1) }
}

struct Note<Target: Equatable>: Equatable {
    let text: String
    let targets: [Target?]  // Keep the position of each unresolved reference.
}

struct References<Target: Equatable>: Equatable {
    let selection: Target?
    let notes: [Note<Target>]

    func map<U>(_ resolve: (Target) throws -> U?) rethrows -> References<U> {
        try References<U>(
            selection: selection.flatMap(resolve),
            notes: notes.map { note in
                try Note<U>(text: note.text, targets: note.targets.map { try $0.flatMap(resolve) })
            }
        )
    }
}

struct Bookmark {
    let snapshot: Snapshot
    let references: References<[Int]>
}

public struct GardenGuide {
    let snapshot: Snapshot
    public let editor: StoryEditor
    let references: References<StoryEditor.Key>

    public var revision: UInt64 { snapshot.revision }
    public var selection: StoryEditor.Key? { references.selection }

    var bookmark: Bookmark {
        Bookmark(snapshot: snapshot, references: references.map { editor.paths[$0] })
    }

    // Only rebind on a known reopen. The host supplies the identity independently.
    static func reopen(_ story: Story, as identity: Snapshot?, using saved: Bookmark) throws -> Self? {
        guard let identity, identity == saved.snapshot else { return nil }
        let editor = StoryEditor(story)
        let rebound = try saved.references.map { try editor.key(at: $0) }
        return Self(snapshot: identity, editor: editor, references: rebound)
    }

    func advancing(to next: StoryEditor) -> Self {
        let surviving = references.map { next.paths[$0] == nil ? nil : $0 }
        return Self(snapshot: snapshot.next, editor: next, references: surviving)
    }

    public mutating func accept(_ apply: (StoryEditor, UInt64) throws -> StoryEditor) throws {
        let candidate = try apply(editor, revision)
        self = advancing(to: candidate)
    }

    public func hasSameState(as other: Self) -> Bool {
        snapshot == other.snapshot && references == other.references &&
            editor.story == other.editor.story && editor.paths == other.editor.paths
    }
}
