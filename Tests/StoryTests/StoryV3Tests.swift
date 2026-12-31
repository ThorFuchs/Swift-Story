import Foundation
import Story
import Testing

private typealias V3 = StoryV3
private let leaf = #"{"version":3,"title":"Gate","answer":null,"structure":{"leaf":{}},"arguments":[],"relations":[],"adjuncts":[]}"#

private func decode(_ text: String) throws -> V3 {
    try JSONDecoder().decode(V3.self, from: Data(text.utf8))
}

private func group(_ children: String, reason: String = "null", note: String = "") -> String {
    #"{"version":3,"title":"Paths","answer":"North","structure":{"ownerSupport":{}},"arguments":[\#(children)],"relations":[\#(reason)],"adjuncts":[\#(note)]}"#
}

@Test func answerStatesAndConclusion() throws {
    let gate = try decode(leaf)
    for answer: String? in [nil, "No", ""] {
        let node = try V3(question: "Is the gate open?", answer: answer)
        #expect(try JSONDecoder().decode(V3.self, from: JSONEncoder().encode(node)).answer == answer)
    }
    for count in 2...4 {
        let args = Array(repeating: gate, count: count)
        let joint = try V3(answer: "Open", structure: .ownerSupport, arguments: args, relations: [nil])
        let claim = try V3(answer: "Open", structure: .support(claim: 2), arguments: args, relations: [nil])
        #expect(claim != joint)
        #expect(try JSONDecoder().decode(V3.self, from: JSONEncoder().encode(joint)) == joint)
    }
    for shape: V3.Structure in [.leaf, .contrast, .ownerSupport, .support(claim: 1)] {
        #expect(throws: Story.ValidationError.invalidArity) {
            try V3(answer: nil, structure: shape, arguments: [gate], relations: [nil])
        }
    }
    #expect(throws: Story.ValidationError.invalidClaim(0)) {
        try V3(answer: nil, structure: .support(claim: 0), arguments: [gate, gate], relations: [nil])
    }
}

@Test func liftWithoutReinterpretation() throws {
    let rose = try Story(title: "Rose", message: "", content: "🌹")
    let old = try Story(title: "Garden", message: "No", content: "", structure: .support(claim: 2),
                        arguments: [rose, rose], relations: [nil],
                        adjuncts: [.init(role: "note", text: "", target: [2])])
    let bytes = try JSONEncoder().encode(old)
    let lifted = try V3(lifting: old)
    #expect(lifted == (try V3(lifting: RecursiveStory(lifting: old))))
    #expect(lifted.structure == .support(claim: 2))
    #expect(lifted.answer == "No" && lifted.question == nil && lifted.content == "")
    #expect(lifted.relations == [nil])
    #expect(lifted.adjuncts.first?.target == [.argument(2)])
    #expect(try lifted.at([.adjunct(1)]).answer == "")
    #expect(try lifted.at([.argument(2)]).content == "🌹")
    let v2 = try RecursiveStory(message: "", structure: .contrast, arguments: [.init(message: "G"), .init(message: "P")],
                                relations: [.init(message: "")],
                                adjuncts: [.init(role: "note", story: .init(message: "Map"), target: [.relation(1)])])
    let next = try V3(lifting: v2)
    #expect(try next.at([.relation(1)]).answer == "")
    #expect(next.adjuncts[0].target == [.relation(1)])
    #expect(try JSONDecoder().decode(Story.self, from: bytes) == old)
    #expect(throws: (any Error).self) { try JSONDecoder().decode(RecursiveStory.self, from: JSONEncoder().encode(next)) }
}

@Test func rejectInvalidV3Branches() throws {
    let pair = leaf + "," + leaf
    let bad = leaf.replacingOccurrences(of: "version\":3", with: "version\":2")
    for invalid in [bad, group(bad + "," + leaf), group(pair, reason: bad),
                    group(pair, note: #"{"role":"note","story":\#(bad)}"#),
                    group(pair, reason: "null,null"), group(pair, reason: ""),
                    leaf.replacingOccurrences(of: #""answer":null,"#, with: ""),
                    leaf.replacingOccurrences(of: #""answer":null"#, with: #""answer":null,"message":"" "#)] {
        #expect(throws: (any Error).self) { try decode(invalid) }
    }
    let gate = try decode(leaf)
    for target: StoryPath in [[], [.argument(0)], [.relation(1)], [.adjunct(1)], [.argument(2), .argument(1)]] {
        #expect(throws: (any Error).self) {
            try V3(answer: nil, structure: .contrast, arguments: [gate, gate], relations: [nil],
                   adjuncts: [.init(role: "note", story: gate, target: target)])
        }
    }
}

@Test func v3AggregateLimits() throws {
    let note = #"{"role":"note","story":\#(leaf)}"#
    let wide = Array(repeating: leaf, count: 4093).joined(separator: ",")
    let full = try decode(group(wide, reason: leaf, note: note))
    #expect(throws: Story.ValidationError.decodingSizeExceeded) {
        try decode(group(wide + "," + leaf, reason: leaf, note: note))
    }
    #expect(throws: Story.ValidationError.decodingSizeExceeded) {
        try V3(answer: nil, adjuncts: [.init(role: "note", story: full)])
    }
    let pair = leaf + "," + leaf
    var deep = leaf
    for i in 0..<64 {
        switch i % 3 {
        case 0: deep = group(leaf + "," + deep)
        case 1: deep = group(pair, reason: deep)
        default: deep = group(pair, note: #"{"role":"note","story":\#(deep)}"#)
        }
    }
    let deepest = try decode(deep)
    let over = group(pair, reason: deep)
    #expect(throws: Story.ValidationError.decodingDepthExceeded) { try decode(over) }
    #expect(throws: Story.ValidationError.decodingDepthExceeded) {
        try V3(answer: nil, adjuncts: [.init(role: "note", story: deepest)])
    }
}
