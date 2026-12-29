import Foundation
import JSON
import JSONPatch
import Story

extension StoryJSON {
    /// An RFC 6902 document and its host-supplied base revision. The revision
    /// travels separately from the bytes and never becomes a Story field.
    public struct Patch: Sendable {
        public let data: Data
        public let baseRevision: UInt64

        /// Incoming bytes are untrusted until applied to the expected revision.
        public init(data: Data, baseRevision: UInt64) {
            self.data = data
            self.baseRevision = baseRevision
        }
    }

    /// A value diff for exchange. Equal occurrences can move without a value change.
    public func difference(from source: Story, to target: Story, baseRevision: UInt64) throws -> Patch {
        let diff = try JSONPatch.difference(
            from: value(for: source), to: value(for: target), options: .init(limits: Self.limits)
        )
        let data = try Self.write(.array(diff.operations.map(Self.wireOperation)))
        return Patch(data: data, baseRevision: baseRevision)
    }

    /// Stage an external snapshot change. Success starts a new key history.
    /// The host owns the revision counter and commits it with the returned editor.
    public func applying(_ patch: Patch, to editor: StoryEditor, currentRevision: UInt64) throws -> StoryEditor {
        guard patch.baseRevision == currentRevision else { throw Failure.staleRevision }
        let options = JSONPatchOptions(limits: Self.limits)
        let raw = try JSON.parse(patch.data, options: .init(limits: Self.limits))
        let operations = try JSONPatch(json: raw, options: options)
        let result = try operations.applying(to: value(for: editor.story), options: options)
        guard case .document(let candidate) = result else { throw Failure.removedRoot }
        return try StoryEditor(decode(candidate))
    }

    // Swift-JSON 2.2 exposes the operations and pointer escaping publicly.
    // Its patch-to-JSON method is package-only.
    private static func wireOperation(_ operation: JSONPatchOperation) -> JSON {
        let path = JSON.string(operation.path.string)
        switch operation {
        case .add(_, let value): return ["op": "add", "path": path, "value": value]
        case .remove: return ["op": "remove", "path": path]
        case .replace(_, let value): return ["op": "replace", "path": path, "value": value]
        case .move(let from, _): return ["op": "move", "path": path, "from": .string(from.string)]
        case .copy(let from, _): return ["op": "copy", "path": path, "from": .string(from.string)]
        case .test(_, let value): return ["op": "test", "path": path, "value": value]
        }
    }
}
