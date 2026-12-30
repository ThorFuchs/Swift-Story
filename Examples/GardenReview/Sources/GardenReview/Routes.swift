import Foundation
import Story

public enum Garden {
    public static func routes() throws -> RecursiveStory {
        let north = try RecursiveStory(title: "North", message: "North measures 3 km.", content: "North gate to pond, survey N.")
        let south = try RecursiveStory(title: "South", message: "South measures 5 km.", content: "South gate to pond, survey S.")
        let claim = try RecursiveStory(title: "Choice", message: "North is shorter.")
        let scope = try RecursiveStory(
            title: "Access", message: "Only open paths count.", content: "Check the north bridge gate.",
            adjuncts: [.init(role: "exception", story: RecursiveStory(message: "If the north bridge closes, avoid North."))]
        )
        let reason = try RecursiveStory(
            title: "Comparison", message: "Compare distances over the same garden section.",
            structure: .contrast,
            arguments: [RecursiveStory(message: "Start at the gates."), RecursiveStory(message: "Finish at the pond.")],
            relations: [scope],
            adjuncts: [.init(role: "check", story: RecursiveStory(message: "Check the gate signs."), target: [.argument(1)])]
        )
        return try RecursiveStory(title: "Garden routes", message: "Take North for the shorter walk.",
                                  structure: .support(claim: 1), arguments: [claim, north, south], relations: [reason])
    }

    public static func roundTrip() throws -> RecursiveStory {
        let source = try routes()
        let bytes = try JSONEncoder().encode(source)
        let reopened = try JSONDecoder().decode(RecursiveStory.self, from: bytes)
        precondition(reopened == source)
        return reopened
    }
}
