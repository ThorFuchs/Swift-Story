import Story

// Run the same host checks with Codable and with the optional StoryJSON codec.
public func checkGarden(roundTrip: (Story) throws -> Story) throws -> GardenGuide {
    let bench = try Story(title: "Bench", message: "Rest here", content: "Shaded")
    func walk(_ name: String, past landmark: String) throws -> Story {
        let stop = try Story(title: landmark, message: "First stop", content: "")
        return try Story(title: name, message: "Garden walk", content: "",
                         structure: .support(claim: 1), arguments: [stop, bench], relations: [nil])
    }
    let garden = try Story(
        title: "Garden", message: "Choose a walk", content: "", structure: .contrast,
        arguments: [walk("East", past: "Pond"), walk("West", past: "Oaks")], relations: [nil]
    )
    let original = StoryEditor(garden)
    let east = try original.key(at: [1])
    let west = try original.key(at: [2])
    let pond = try original.key(at: [1, 1])
    let selected = try original.key(at: [1, 2])
    let other = try original.key(at: [2, 2])
    let first = GardenGuide(
        snapshot: Snapshot(document: "garden", revision: 1), editor: original,
        references: References(selection: selected, notes: [
            Note(text: "Watch the pond.", targets: [selected]),
            Note(text: "Listen to the oaks.", targets: [other]),
            Note(text: "Both walks offer shade.", targets: [selected, other])
        ])
    )

    let swapped = first.advancing(to: try original.replacingArguments(
        of: original.key(at: []), with: [.existing(west), .existing(east)]
    ))
    // The old path still returns an equal bench on the wrong walk.
    let wrong = try swapped.editor.story.at([1, 2])
    precondition(wrong == bench && swapped.editor.paths[other] == [1, 2])
    precondition(swapped.editor.paths[selected] == [2, 2] && swapped.references == first.references)

    let rose = try Story(title: "Rose", message: "Pause here", content: "")
    let moved = swapped.advancing(to: try swapped.editor.replacingArguments(
        of: east, with: [.existing(pond), .insert(rose), .existing(selected)]
    ))
    precondition(moved.references == first.references && moved.editor.paths[selected] == [2, 3])

    // Removing the bench and inserting an equal copy at its old path retires the key.
    let flower = try moved.editor.key(at: [2, 2])
    let removed = moved.advancing(to: try moved.editor.replacingArguments(
        of: east, with: [.existing(pond), .existing(flower)]
    ))
    let replaced = removed.advancing(to: try removed.editor.replacingArguments(
        of: east, with: [.existing(pond), .existing(flower), .insert(bench)]
    ))
    precondition(replaced.editor.story == moved.editor.story)
    for guide in [removed, replaced] {
        precondition(guide.editor.paths[selected] == nil && guide.selection == nil)
        precondition(guide.references.notes.map(\.targets) == [[nil], [other], [nil, other]])
        let missing = try guide.reading()
        precondition(missing.sourceMap.contains("line 5 -> unresolved + [1, 2]"))
    }

    // Undo from the complete saved editor and its notes. Never reuse a revision.
    let current = GardenGuide(snapshot: replaced.snapshot.next, editor: moved.editor,
                              references: moved.references)
    let saved = current.bookmark
    precondition(saved.references.selection == [2, 3])
    let view = try current.reading()
    let repeated = try current.reading()
    precondition(repeated == view)
    precondition(view.markdown == """
    # Garden

    - East — Bench. Rest here. Watch the pond.
    - West — Bench. Rest here. Listen to the oaks.
    - Both walks offer shade.
    - Return to East — Bench. Rest here.
    """)
    precondition(view.sourceMap == """
    garden@6
    line 3 -> [2, 3]
    line 4 -> [1, 2]
    line 5 -> [2, 3] + [1, 2]
    line 6 -> [2, 3]
    """)

    let decoded = try roundTrip(current.editor.story)
    precondition(decoded == current.editor.story)
    let foreign = Snapshot(document: "another-garden", revision: current.revision)
    for identity in [nil, foreign, moved.snapshot, replaced.snapshot] {
        let rejected = try GardenGuide.reopen(decoded, as: identity, using: saved)
        precondition(rejected == nil)
    }
    let stale = try GardenGuide.reopen(decoded, as: current.snapshot, using: first.bookmark)
    precondition(stale == nil)
    // Reject a broken note target even if the snapshot ID and selection are valid.
    let damaged = Bookmark(snapshot: saved.snapshot, references: References(
        selection: saved.references.selection, notes: [Note(text: "Lost bench", targets: [[2, 4]])]
    ))
    do {
        _ = try GardenGuide.reopen(decoded, as: current.snapshot, using: damaged)
        fatalError("Rebound an invalid note")
    } catch Story.ValidationError.invalidPath([2, 4]) {}
    guard let opened = try GardenGuide.reopen(decoded, as: current.snapshot, using: saved) else {
        fatalError("Expected the saved garden snapshot")
    }
    precondition(opened.editor.paths[selected] == nil && opened.editor.paths[other] == nil)
    precondition(opened.bookmark.references == saved.references)
    let restored = try opened.reading()
    precondition(restored == view)
    print(restored.markdown)
    print("\nSource map\n\(restored.sourceMap)")
    return opened
}
