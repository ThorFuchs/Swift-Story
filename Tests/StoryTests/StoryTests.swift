import Foundation
import Story
import Testing

@Test func readingGuideExample() throws {
    let north = try Story(title: "North", message: "Short route", content: "3 km")
    let south = try Story(title: "South", message: "Long route", content: "5 km")
    let routes = try Story(
        title: "Routes", message: "The routes differ in length.", content: "Distance",
        structure: .contrast, arguments: [north, south], relations: [nil],
        adjuncts: [.init(role: "note", text: "Includes a detour.", target: [2])]
    )
    let data = try JSONEncoder().encode(routes)
    let restored = try JSONDecoder().decode(Story.self, from: data)
    #expect(restored == routes)
    #expect(try restored.at([2]).content == "5 km")
}

private func leaf() throws -> Story {
    try Story(title: "Sample", message: "The sample is small.", content: "3 items")
}

@Test func distinctPathsCanLeadToEqualValues() throws {
    let item = try leaf()
    let pair = try Story(
        title: "Pair", message: "Two samples", content: "",
        structure: .contrast, arguments: [item, item], relations: ["Size"],
        adjuncts: [.init(role: "note", text: "First sample only", target: [1])]
    )
    let root = try Story(
        title: "Overview", message: "Compare the samples.", content: "",
        structure: .support(claim: 2), arguments: [pair, item, pair], relations: [nil],
        adjuncts: [.init(role: "limit", text: "Applies to the overview"),
                   .init(role: "note", text: "Last sample only", target: [3, 2])]
    )
    #expect(try root.at([]) == root)
    let first = try root.at([1, 1])
    let last = try root.at([3, 2])
    #expect(first == last)
    #expect(try root.at([3]).adjuncts.first?.target == [1])
    #expect(root.adjuncts.first?.target == nil)
    #expect(root.adjuncts.last?.target == [3, 2])
    let data = try JSONEncoder().encode(root)
    #expect(try JSONDecoder().decode(Story.self, from: data) == root)
}

@Test func rejectsMalformedShapes() throws {
    let item = try leaf()
    func build(_ kind: Story.Structure, _ count: Int, _ slots: [String?]) throws {
        _ = try Story(title: "", message: "", content: "", structure: kind,
                      arguments: Array(repeating: item, count: count), relations: slots)
    }
    #expect(throws: Story.ValidationError.invalidArity) { try build(.leaf, 1, []) }
    for count in [0, 1, 3] {
        #expect(throws: Story.ValidationError.invalidArity) { try build(.contrast, count, [nil]) }
    }
    #expect(throws: Story.ValidationError.invalidArity) { try build(.support(claim: 1), 1, [nil]) }
    for index in [Int.min, 0, 3, Int.max] {
        #expect(throws: Story.ValidationError.invalidClaim(index)) {
            try build(.support(claim: index), 2, [nil])
        }
    }
    #expect(throws: Story.ValidationError.invalidRelationCount) { try build(.leaf, 0, [nil]) }
    #expect(throws: Story.ValidationError.invalidRelationCount) { try build(.contrast, 2, []) }
    #expect(throws: Story.ValidationError.invalidRelationCount) {
        try build(.support(claim: 1), 3, [nil, nil])
    }
}

@Test func validatesTargetsWithinOwner() throws {
    let item = try leaf()
    func attach(_ path: [Int]) throws {
        _ = try Story(title: "", message: "", content: "", structure: .contrast,
                      arguments: [item, item], relations: [nil],
                      adjuncts: [.init(role: "note", text: "Local note", target: path)])
    }
    #expect(throws: Story.ValidationError.emptyTarget) { try attach([]) }
    for path in [[0], [Int.min], [Int.max], [3], [2, 1]] {
        #expect(throws: Story.ValidationError.invalidPath(path)) { try attach(path) }
    }
}

@Test func decodingValidatesEveryOccurrence() throws {
    let item = try leaf()
    let pair = try Story(title: "", message: "", content: "", structure: .contrast,
                         arguments: [item, item], relations: [nil])
    let data = try JSONEncoder().encode(pair)
    let raw = try JSONSerialization.jsonObject(with: data)
    let object = try #require(raw as? [String: Any])
    func decode(_ key: String, _ replacement: Any) throws {
        var changed = object
        changed[key] = replacement
        let bytes = try JSONSerialization.data(withJSONObject: changed)
        _ = try JSONDecoder().decode(Story.self, from: bytes)
    }
    #expect(throws: Story.ValidationError.unsupportedVersion(2)) { try decode("version", 2) }
    #expect(throws: Story.ValidationError.invalidArity) { try decode("arguments", [Int]()) }
    #expect(throws: Story.ValidationError.invalidRelationCount) { try decode("relations", [Int]()) }
    let note: [String: Any] = ["role": "note", "text": "Missing argument", "target": [3]]
    #expect(throws: Story.ValidationError.invalidPath([3])) { try decode("adjuncts", [note]) }
    var children = try #require(object["arguments"] as? [[String: Any]])
    children[1]["version"] = 9
    #expect(throws: Story.ValidationError.unsupportedVersion(9)) { try decode("arguments", children) }
}
