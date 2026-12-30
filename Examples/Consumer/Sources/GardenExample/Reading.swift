import Story

public struct Reading: Equatable {
    public let markdown: String
    public let sourceMap: String
}

extension GardenGuide {
    // All fixture strings fit on one Markdown line. Record each appearance as we write it.
    public func reading() throws -> Reading {
        let saved = bookmark
        var lines = ["# \(editor.story.title)", ""]
        var sources = ["\(snapshot.document)@\(revision)"]
        func append(_ text: String, targets: [[Int]?]) {
            lines.append("- \(text)")
            let paths = targets.map { $0.map { String(describing: $0) } ?? "unresolved" }
            sources.append("line \(lines.count) -> \(paths.joined(separator: " + "))")
        }

        func stop(_ path: [Int]?) throws -> String {
            guard let path else { return "[unresolved]" }
            let leaf = try editor.story.at(path)
            let walk = try editor.story.at(Array(path.dropLast()))
            return "\(walk.title) — \(leaf.title). \(leaf.message)."
        }

        for note in saved.references.notes {
            if note.targets.count == 1 {
                append("\(try stop(note.targets[0])) \(note.text)", targets: note.targets)
            } else {
                append(note.text, targets: note.targets)
            }
        }
        let selected = saved.references.selection
        append("Return to \(try stop(selected))", targets: [selected])
        return Reading(markdown: lines.joined(separator: "\n"), sourceMap: sources.joined(separator: "\n"))
    }
}
