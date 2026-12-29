import Foundation
import JSON
import JSONPatch
import JSONSchema
import Story

/// A reusable, offline codec for the closed Story v1 exchange format.
public struct StoryJSON: Sendable {
    public enum Failure: Error, Equatable, Sendable {
        case invalidShape
        case staleRevision
        case removedRoot
    }

    private let plan: CompiledJSONSchema

    /// A Story edge crosses an array and a node. Allow space for the deepest
    /// adjunct and for a patch array wrapping a whole document.
    static let limits: JSONLimits = {
        var limits = JSONLimits.balanced
        limits[.maxDepth] = 2 * UInt64(Story.maximumDecodingDepth) + 8
        limits[.pointerTokens] = limits[.maxDepth]
        return limits
    }()

    /// Compile the bundled Draft 2020-12 schema once per codec.
    public init() throws {
        guard let url = Bundle.module.url(forResource: "story-v1.schema", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let schema = try JSONSchemaDocument(JSON.parse(Data(contentsOf: url)))
        plan = try JSONSchemaCompiler().compile(schema)
    }

    /// The schema checks shape. Use decode for the complete domain checks.
    public var schema: JSON { plan.document.raw }

    private func validateShape(_ value: JSON) throws {
        let options = JSONSchemaOptions(limits: Self.limits, output: .flag)
        guard try plan.validate(value, options: options).isValid else { throw Failure.invalidShape }
    }

    /// Parse strict UTF-8 JSON, then check the schema and the Story invariants.
    public func decode(_ data: Data) throws -> Story {
        try decode(JSON.parse(data, options: .init(limits: Self.limits)))
    }

    /// Import an existing Swift-JSON value without reserializing it.
    public func decode(_ value: JSON) throws -> Story {
        try validateShape(value)
        return try value.decode(Story.self, coding: .init(limits: Self.limits))
    }

    /// Refuse oversized local trees before traversing them with the JSON encoder.
    public func value(for story: Story) throws -> JSON {
        try story.validateDecodingLimits()
        let value = try JSON(encoding: story, coding: .init(limits: Self.limits))
        try validateShape(value)
        return value
    }

    public func encode(_ story: Story) throws -> Data {
        try Self.write(value(for: story))
    }

    static func write(_ value: JSON) throws -> Data {
        try JSONWriter(options: .init(limits: limits, keyOrder: .scalar)).write(value)
    }
}
