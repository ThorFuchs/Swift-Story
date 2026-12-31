import Foundation
import Story
import StoryJSON
import Testing
@testable import ArchiveConsumer

private func read(_ bytes: Data) throws -> GardenArchive {
    try JSONDecoder().decode(GardenArchive.self, from: bytes)
}

@Test func goldenRoutes() throws {
    let v1 = try GardenArchive.fixture(1)
    let v2 = try GardenArchive.fixture(2)
    let v3 = try GardenArchive.fixture(3)
    guard case .v1(let first) = try read(v1), case .v2(let second) = try read(v2),
          case .v3(let current) = try read(v3) else { throw GardenArchive.Failure.mismatch }

    let strict = try StoryJSON()
    #expect(try strict.decode(v1) == first)
    for newer in [v2, v3] {
        #expect(throws: StoryJSON.Failure.invalidShape) { try strict.decode(newer) }
    }
    let encoder = JSONEncoder()
    let decoder = JSONDecoder()
    #expect(try decoder.decode(Story.self, from: encoder.encode(first)) == first)
    #expect(try decoder.decode(RecursiveStory.self, from: encoder.encode(second)) == second)
    #expect(try decoder.decode(StoryV3.self, from: encoder.encode(current)) == current)
    #expect(try StoryV3(lifting: first).adjuncts[0].target == [.argument(2)])
    let key: StoryPath = [.relation(1), .relation(1)]
    for node in [try StoryV3(lifting: second), current] {
        #expect(try node.at(key).adjuncts[0].target == [.argument(2)])
        #expect(try node.at(key + [.adjunct(1)]).answer == "Only while the pond bridge is open.")
        #expect(try node.at(key).relations == [nil])
    }
    #expect(current.question == "Which path is faster?" && current.answer == nil)
    #expect(current.arguments.map(\.answer) == ["300 m", "500 m"])
    #expect(try current.at(key).structure == .ownerSupport)
    #expect(try current.at(key).arguments.count == 2)
    let editor = StoryV3Editor(current)
    let edited = try editor.settingQuestion("Which path is shorter?", at: editor.key(at: []))
    #expect(edited.story.answer == nil)
    #expect(edited.story.arguments == current.arguments)
    #expect(try decoder.decode(StoryV3.self, from: v3) == current)
}

private typealias Object = [String: Any]

private func fixture(_ version: Int) throws -> Object {
    try #require(JSONSerialization.jsonObject(with: GardenArchive.fixture(version)) as? Object)
}

private func reject(_ object: Object) throws {
    let bytes = try JSONSerialization.data(withJSONObject: object)
    #expect(throws: (any Error).self) { try read(bytes) }
}

@Test func rejectAmbiguousOrMixedVersions() throws {
    #expect(throws: (any Error).self) { try read(Data("{".utf8)) }
    for version in 1...3 {
        let source = try fixture(version)
        var wrong = source
        wrong["version"] = 99
        try reject(wrong)
        let extra = version == 3 ? "message" : "answer"
        var ambiguous = source
        ambiguous[extra] = NSNull()
        try reject(ambiguous)
        var children = try #require(source["arguments"] as? [Object])
        children[0][extra] = "North"
        var nested = source
        nested["arguments"] = children
        try reject(nested)
        children[0] = try fixture(version == 1 ? 2 : 1)
        nested["arguments"] = children
        try reject(nested)
    }
}

@Test func rejectMalformedSlotsAndTargets() throws {
    let original = try fixture(3)
    for field in ["title", "version", "answer", "arguments", "structure", "relations", "adjuncts"] {
        var missing = original
        missing.removeValue(forKey: field)
        try reject(missing)
    }
    for slots: [Any] in [[], [NSNull(), NSNull()], [try fixture(2)]] {
        var invalid = original
        invalid["relations"] = slots
        try reject(invalid)
    }
    var bad = original
    bad["answer"] = ["text": "North"]
    try reject(bad)
    let leaf = try #require((original["arguments"] as? [Object])?.first)
    for index in [0, 3] {
        var invalid = original
        invalid["adjuncts"] = [["role": "qualification", "story": leaf, "target": [["argument": ["_0": index]]]]]
        try reject(invalid)
    }
    bad = original
    bad["adjuncts"] = [["role": "qualification", "story": try fixture(2)]]
    try reject(bad)
}
