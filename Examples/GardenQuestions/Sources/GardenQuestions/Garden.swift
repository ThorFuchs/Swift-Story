import Story

enum Garden {
    enum Failure: Error { case missingQuestion(StoryPath), unexpectedArchive }

    static func comparison() throws -> StoryV3 {
        let start = try StoryV3(question: "Where is G?", answer: "At the garden gate.")
        let finish = try StoryV3(question: "Where is P?", answer: "At the pond.")
        let limit = try StoryV3(question: "When is P valid?", answer: "Only while the pond bridge is open.")
        let key = try StoryV3(title: "Map key", question: "What do the marks mean?",
                              answer: "G and P identify the gate and pond.",
                              structure: .ownerSupport, arguments: [start, finish], relations: [nil],
                              adjuncts: [.init(role: "qualification", story: limit, target: [.argument(2)])])
        let marks = try StoryV3(question: "Which marks bound this path?", answer: "G to P.")
        let map = try StoryV3(question: "Which key applies?", answer: "Both use the garden map.")
        let reason = try StoryV3(title: "Comparable distances", question: "Why compare these lengths?",
                                 answer: "Both paths run from the gate to the pond.",
                                 structure: .ownerSupport, arguments: [marks, marks, map], relations: [key])
        let north = try StoryV3(title: "North", question: "How long is North?", answer: "300 m")
        let south = try StoryV3(title: "South", question: "How long is South?", answer: "500 m")
        return try StoryV3(title: "Garden paths", question: "Which path is shorter?", answer: "North is shorter.",
                           structure: .contrast, arguments: [north, south], relations: [reason])
    }

    // Only the analytical profile requires nonblank questions throughout.
    static func checkQuestions(_ story: StoryV3, at path: StoryPath = []) throws {
        guard story.question?.contains(where: { !$0.isWhitespace }) == true else {
            throw Failure.missingQuestion(path)
        }
        for (i, child) in story.arguments.enumerated() {
            try checkQuestions(child, at: path + [.argument(i + 1)])
        }
        for (i, reason) in story.relations.enumerated() {
            if let reason { try checkQuestions(reason, at: path + [.relation(i + 1)]) }
        }
        for (i, note) in story.adjuncts.enumerated() {
            try checkQuestions(note.story, at: path + [.adjunct(i + 1)])
        }
    }
}
