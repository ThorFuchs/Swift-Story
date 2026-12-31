import Foundation
import Story

/// Read the version once. Never try successive decoders until one accepts the bytes.
enum GardenArchive: Decodable {
    case v1(Story)
    case v2(RecursiveStory)
    case v3(StoryV3)

    enum Failure: Error { case ambiguous, unknownFixture, mismatch }
    private enum Field: CodingKey { case version, answer, question, arguments, relations, adjuncts, story }

    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Field.self)
        let version = try c.decode(Int.self, forKey: .version)
        switch version {
        case Story.formatVersion:
            let source = try Story(from: decoder)
            try Self.checkLegacy(decoder, recursive: false)
            self = .v1(source)
        case RecursiveStory.formatVersion:
            let source = try RecursiveStory(from: decoder)
            try Self.checkLegacy(decoder, recursive: true)
            self = .v2(source)
        case StoryV3.formatVersion:
            self = .v3(try StoryV3(from: decoder))
        default: throw Story.ValidationError.unsupportedVersion(version)
        }
    }

    // Only traverse after the native reader has enforced its depth and size limits.
    // Legacy Codable readers ignore extra keys. Do not lose v3 text that way.
    private static func checkLegacy(_ decoder: any Decoder, recursive: Bool) throws {
        let c = try decoder.container(keyedBy: Field.self)
        guard !c.contains(.answer), !c.contains(.question) else { throw Failure.ambiguous }
        var arguments = try c.nestedUnkeyedContainer(forKey: .arguments)
        while !arguments.isAtEnd {
            try checkLegacy(arguments.superDecoder(), recursive: recursive)
        }
        guard recursive else { return }
        var reasons = try c.nestedUnkeyedContainer(forKey: .relations)
        while !reasons.isAtEnd {
            if try !reasons.decodeNil() { try checkLegacy(reasons.superDecoder(), recursive: true) }
        }
        var notes = try c.nestedUnkeyedContainer(forKey: .adjuncts)
        while !notes.isAtEnd {
            let item = try notes.nestedContainer(keyedBy: Field.self)
            try checkLegacy(item.superDecoder(forKey: .story), recursive: true)
        }
    }

    static func fixture(_ version: Int) throws -> Data {
        guard let url = Bundle.module.url(forResource: "garden-v\(version)", withExtension: "json",
                                          subdirectory: "Fixtures") else { throw Failure.unknownFixture }
        return try Data(contentsOf: url)
    }
}
