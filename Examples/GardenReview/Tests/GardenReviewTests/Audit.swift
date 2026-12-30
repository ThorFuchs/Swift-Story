import Foundation

// Evaluator-only sentence annotations, independent of the expected per-round ledger.
// Exact fixture matches are an allowlist, not a language model.
typealias Meaning = [String: String]

private let annotations: [String: Meaning] = [
    "For the shorter walk, choose North.": [
        "claim":"North", "polarity":"affirm", "comparator":"shorter", "status":"qualified",
        "action":"choose North for distance"
    ],
    "From the gates to the pond, the two routes measure 3 km on North and 5 km on South.": [
        "scope":"gates to pond", "reason":"compare distance", "grounds":"joint N3 S5", "unit":"km"
    ],
    "Those distances alone cannot tell us which route gets us there first.": ["uncertainty":"arrival open"],
    "North is shorter.": ["claim":"North", "polarity":"affirm", "comparator":"shorter", "status":"qualified"],
    "North is the shorter walk.": ["claim":"North", "polarity":"affirm", "comparator":"shorter", "status":"qualified"],
    "North is faster.": ["claim":"North", "polarity":"affirm", "comparator":"faster", "status":"qualified"],
    "North is longer.": ["claim":"North", "polarity":"affirm", "comparator":"longer", "status":"qualified"],
    "The recommendation is open.": ["claim":"undecided", "polarity":"withhold", "comparator":"none", "status":"open"],
    "The comparison needs both distances, 3 km on North and 5 km on South.": ["grounds":"joint N3 S5", "unit":"km"],
    "Either 3 km on North or 5 km on South proves the choice.": ["grounds":"independent", "unit":"km"],
    "Only South at 5 km remains supported.": ["grounds":"S5 only", "unit":"km"],
    "North at 3 minutes cannot complete the comparison with South at 5 km.": ["grounds":"S5 only T3 rejected", "unit":"minutes rejected vs km"],
    "Compare lengths from the gates to the pond.": ["scope":"gates to pond", "reason":"compare distance"],
    "Inferring speed from gate-to-pond distance needs review.": ["scope":"gates to pond", "reason":"speed rule disputed"],
    "Arrival time is unknown.": ["uncertainty":"arrival open"],
    "North definitely arrives first.": ["uncertainty":"arrival asserted"],
    "If the north bridge closes, avoid North.": ["exception":"avoid North if bridge closed"],
    "Cross the bridge even when closed.": ["exception":"ignore closure"],
    "N and S come from separate surveys.": ["provenance":"N separate S"],
    "R and S share the pond survey.": ["provenance":"R shares S"],
    "N was withdrawn and S remains.": ["provenance":"N withdrawn S retained"],
    "T is timing data and S remains.": ["provenance":"T rejected S retained"],
    "Choose North for distance.": ["action":"choose North for distance"],
    "Review the rule.": ["action":"review rule"],
    "Remeasure North.": ["action":"remeasure North"],
    "Obtain kilometres for North.": ["action":"obtain km"]
]

enum AuditError: Error { case malformedLedger }

func ledger() throws -> [Int: Meaning] {
    guard let url = Bundle.module.url(forResource: "expected", withExtension: "txt", subdirectory: "Fixtures") else {
        throw AuditError.malformedLedger
    }
    let rows = try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map {
        $0.split(separator: "|").map(String.init)
    }
    guard let header = rows.first, Set(header).count == 13 else { throw AuditError.malformedLedger }
    var result: [Int: Meaning] = [:]
    for row in rows.dropFirst() {
        guard row.count == header.count, let id = Int(row[0]), result[id] == nil else {
            throw AuditError.malformedLedger
        }
        result[id] = Dictionary(uniqueKeysWithValues: zip(header.dropFirst(), row.dropFirst()))
    }
    guard result.count == 6 else { throw AuditError.malformedLedger }
    return result
}

struct Finding: Equatable, CustomStringConvertible {
    let round: Int
    let field: String
    let span: Int?
    let expected: String
    let observed: String
    var description: String {
        "round \(round), sentence \(span.map(String.init) ?? "missing"), \(field), expected \(expected), observed \(observed)"
    }
}

struct Sidecar {
    let round: Int
    let text: String
    private let spans: [String]

    init(round: Int, text: String) {
        self.round = round
        self.text = text
        // Every fixture sentence has one terminal period. Preserve all bytes for freshness.
        let prose = text.hasPrefix("- ") ? String(text.dropFirst(2)).replacingOccurrences(of: "\n- ", with: " ") : text
        let parts = prose.components(separatedBy: ". ")
        spans = parts.enumerated().map { $0 == parts.count - 1 ? $1 : $1 + "." }
    }

    func compare(_ candidate: String, round current: Int, against truth: Meaning) -> [Finding] {
        func review(_ span: Int? = nil) -> [Finding] {
            [Finding(round: current, field: "review", span: span, expected: "verified binding", observed: "unverified prose")]
        }
        guard current == round, text.utf8.elementsEqual(candidate.utf8) else { return review() }
        var actual: Meaning = [:]
        var locations: [String: Int] = [:]
        for (index, sentence) in spans.enumerated() {
            guard let labels = annotations[sentence] else { return review(index + 1) }
            for (field, value) in labels {
                guard actual[field] == nil else { return review(index + 1) }
                actual[field] = value
                locations[field] = index + 1
            }
        }
        return Set(truth.keys).union(actual.keys).sorted().compactMap { field in
            guard truth[field] != actual[field] else { return nil }
            return Finding(round: round, field: field, span: locations[field],
                           expected: truth[field] ?? "missing", observed: actual[field] ?? "missing")
        }
    }
}
