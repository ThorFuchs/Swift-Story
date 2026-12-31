import Story

/// A read request selects a view. Only authoring commands change the stored inquiry.
struct GardenDesk {
    enum Query { case headline, question, answer, brief, detail }
    enum Field { case title, question, answer, argument, reason, qualification }
    enum Failure: Error, Equatable { case shortfall(required: Int), stale, review }
    final class Revision {}

    struct Line: Equatable {
        let path: StoryPath
        let field: Field
        let text: String
    }

    struct View {
        fileprivate let revision: Revision
        let lines: [Line]
    }

    private(set) var editor: StoryV3Editor
    private var revision = Revision()
    private(set) var needsReview = false

    init(_ reviewed: StoryV3) { editor = StoryV3Editor(reviewed) }

    mutating func ask(_ question: String) throws {
        let root = try editor.key(at: [])
        let changed = try editor.settingQuestion(question, at: root)
        // The distances do not establish travel time. Publish neither intermediate snapshot.
        try revise(changed.settingAnswer(nil, at: root))
    }

    mutating func propose(_ answer: String?) throws {
        try revise(editor.settingAnswer(answer, at: editor.key(at: [])))
    }

    private mutating func revise(_ candidate: StoryV3Editor) throws {
        try Garden.checkQuestions(candidate.story)
        editor = candidate
        revision = Revision()
        needsReview = true
    }

    func read(_ query: Query, words: Int) throws -> View {
        let root = editor.story
        let headline = Line(path: [], field: .title, text: needsReview ? "Headline under review" : root.title)
        let question = Line(path: [], field: .question, text: root.question ?? "No question")
        let answer = Line(path: [], field: .answer, text: root.answer ?? "Open")
        var lines: [Line]
        switch query {
        case .headline: lines = [headline]
        case .question: lines = [question]
        case .answer: lines = [answer]
        case .brief, .detail:
            lines = [headline, question, answer]
            // Keep each joint group in reading order. Promote every required qualification
            // in the short view without changing its source address.
            let extra: [Line] = try root.fold(context: Field.answer, refine: { _, _, role in
                switch role {
                case .rationale: return .reason
                case .adjunct: return .qualification
                default: return .argument
                }
            }) { input in
                var rows: [Line] = []
                if !input.path.isEmpty && (query == .detail || input.context == .qualification) {
                    let node = input.story
                    let text = [node.question, node.answer ?? "Open"].compactMap { $0 }.joined(separator: " ")
                    rows.append(Line(path: input.path, field: input.context, text: text))
                }
                return rows + input.children.flatMap(\.result)
            }
            lines += extra
        }
        let count = lines.reduce(0) { $0 + $1.text.split(whereSeparator: \.isWhitespace).count }
        guard count <= words else { throw Failure.shortfall(required: count) }
        return View(revision: revision, lines: lines)
    }

    func current(_ view: View) throws -> [Line] {
        guard view.revision === revision else { throw Failure.stale }
        return view.lines
    }

    func memo() throws -> String {
        guard !needsReview else { throw Failure.review }
        return try read(.brief, words: .max).lines.map(\.text).joined(separator: " ")
    }
}
