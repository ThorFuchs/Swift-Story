import Foundation
import Story
import Testing

private typealias Tree = RecursiveStory
private let leaf = #"{"version":2,"title":"","message":"Rose","content":"","structure":{"leaf":{}},"arguments":[],"relations":[],"adjuncts":[]}"#

private func decode(_ text: String) throws -> Tree {
    try JSONDecoder().decode(Tree.self, from: Data(text.utf8))
}

private func group(_ children: String, slot: String = "null", notes: String = "") -> String {
    #"{"version":2,"title":"Garden","message":"","content":"","structure":{"support":{"claim":1}},"arguments":[\#(children)],"relations":[\#(slot)],"adjuncts":[\#(notes)]}"#
}

private func aside(_ story: String) -> String { #"{"role":"exception","story":\#(story)}"# }

@Test func goldenGardenVersions() throws {
    let v1 = #"{"version":1,"title":"","message":"Rose","content":"","structure":{"leaf":{}},"arguments":[],"relations":[],"adjuncts":[]}"#
    let decoder = JSONDecoder()
    let old = try decoder.decode(Story.self, from: Data(v1.utf8))
    #expect(try Tree(lifting: old) == decode(leaf))
    #expect(throws: Story.ValidationError.unsupportedVersion(2)) {
        try decoder.decode(Story.self, from: Data(leaf.utf8))
    }
    #expect(throws: Story.ValidationError.unsupportedVersion(1)) { try decode(v1) }
    let nested = group(leaf + "," + leaf, slot: group(leaf + "," + leaf, slot: leaf, notes: aside(leaf)))
    let tree = try decode(nested)
    #expect(try tree.at([.relation(1), .relation(1)]).message == "Rose")
    let bytes = try JSONEncoder().encode(tree)
    #expect(try decoder.decode(Tree.self, from: bytes) == tree)
    for malformed in [group(leaf), group(leaf + "," + leaf, slot: "null,null"),
                      group(leaf + "," + leaf).replacingOccurrences(of: "claim\":1", with: "claim\":3"),
                      group(leaf + "," + leaf, slot: v1), group(leaf + "," + leaf, notes: aside(v1))] {
        #expect(throws: (any Error).self) { try decode(group(leaf + "," + malformed)) }
    }
}

@Test func migrateTextAndTargets() throws {
    let rose = try Story(title: "Rose", message: "", content: "🌹")
    let text = "Cafe\u{301} garden"
    let path = try Story(title: "", message: "", content: "", structure: .contrast,
                         arguments: [rose, rose], relations: [""],
                         adjuncts: [.init(role: "access", text: text, target: [2]), .init(role: "note", text: "")])
    let tree = try Tree(lifting: Story(title: "", message: "", content: "", structure: .contrast,
                                     arguments: [path, rose], relations: [nil]))
    #expect(tree.relations == [nil])
    #expect(tree.arguments[0].relations[0]?.message == "")
    let notes = tree.arguments[0].adjuncts
    #expect(notes[0].role == "access" && notes[0].target == [.argument(2)])
    #expect(notes[0].story.message.utf8.elementsEqual(text.utf8))
    #expect(notes[1].target == nil)
    let roseTree = try Tree(lifting: rose)
    for target: StoryPath in [[], [.argument(1)], [.adjunct(1)]] {
        #expect(throws: (any Error).self) {
            try Tree(message: "", adjuncts: [.init(role: "note", story: roseTree, target: target)])
        }
    }
}

@Test func allDepthAxes() throws {
    for axes in [[0], [1], [2], [0, 1, 2]] {
        var text = leaf
        for depth in 1...65 {
            switch axes[depth % axes.count] {
            case 0: text = group(text + "," + leaf)
            case 1: text = group(leaf + "," + leaf, slot: text)
            default: text = group(leaf + "," + leaf, notes: aside(text))
            }
            if depth == 64 { _ = try decode(text) }
        }
        let oversized = text
        #expect(throws: Story.ValidationError.decodingDepthExceeded) { try decode(oversized) }
    }
}

@Test func sharedOccurrenceBudget() throws {
    for (count, slot, notes) in [(4095, "null", ""), (4094, leaf, ""), (4094, "null", aside(leaf)),
                                 (4093, leaf, aside(leaf))] {
        let children = Array(repeating: leaf, count: count).joined(separator: ",")
        _ = try decode(group(children, slot: slot, notes: notes))
        #expect(throws: Story.ValidationError.decodingSizeExceeded) {
            try decode(group(children + "," + leaf, slot: slot, notes: notes))
        }
    }
    let rose = try Story(title: "Rose", message: "", content: "")
    let wide = try Story(title: "", message: "", content: "", structure: .support(claim: 1),
                         arguments: Array(repeating: rose, count: 4095), relations: [""])
    let valid = try JSONDecoder().decode(Story.self, from: JSONEncoder().encode(wide))
    #expect(throws: Story.ValidationError.decodingSizeExceeded) { try Tree(lifting: valid) }
    var deep = try Story(title: "", message: "", content: "", adjuncts: [.init(role: "note", text: "")])
    for _ in 0..<64 {
        deep = try Story(title: "", message: "", content: "", structure: .contrast,
                         arguments: [deep, rose], relations: [nil])
    }
    try deep.validateDecodingLimits()
    let source = deep
    #expect(throws: Story.ValidationError.decodingDepthExceeded) { try Tree(lifting: source) }
}
