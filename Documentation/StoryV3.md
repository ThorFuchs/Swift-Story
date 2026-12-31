# Questions and answers in Story v3

Use the dependency-free `Story` product. `StoryV3` is an immutable value. The [garden client](../Examples/GardenQuestions/) compares 300 m with 500 m. Its explanation checks the endpoint marks on each path against one map. The explanation inside that reason identifies the gate and pond, with a qualification on the pond. The client requires a nonblank question even on reasons and qualifications. Authors review whether those questions are meaningful.

## Wire contract

Every node has integer metadata `version: 3`. Its eight semantic fields are:

| Field | Codable representation |
| --- | --- |
| title | Required headline string |
| question | Optional local inquiry, absent or null when unknown |
| answer | Required scalar, a string or explicit null for open |
| content | Optional long-form string, absent or null when unavailable |
| structure | Required tagged object, as below |
| arguments | Required ordered array of complete v3 nodes |
| relations | Required array of slots, each null or a complete v3 node |
| adjuncts | Required array of objects with required string role and v3 story, optional target |

`"No"` answers a question negatively. `""` preserves present empty text. Neither means open. The encoder emits null for an open answer and omits absent optional fields. A node containing a legacy `message` is rejected. Codable is not a closed JSON schema.

| Structure | Ordered children | Conclusion | Slots |
| --- | --- | --- | --- |
| `{"leaf":{}}` | None | Local answer | 0 |
| `{"contrast":{}}` | Two | Ordered comparison | 1 |
| `{"support":{"claim":2}}` | At least two | Selected child (here 2), supported jointly by all others | 1 |
| `{"ownerSupport":{}}` | At least two | Owner's answer, supported jointly by every child | 1 |

A shared slot explains the entire relationship. Use `[null]` for an unexplained relationship. Three grounds are an editorial choice. Two and four work too. No ground becomes a claim by position. The supplied order is the reading order.

Paths use the v2 one-based `StoryStep` encoding. The empty lookup path selects the root. An absent or null target selects the adjunct owner. An explicit target must descend from that owner through arguments or present explanations. Read adjuncts via adjunct steps, never target them. Construction and decoding count the root and every occurrence on all three axes, including duplicates. The maximum is 4,096 occurrences and 64 steps. Limit incoming bytes separately.

## Non-destructive migration

Keep the original bytes and version. Decode as `Story` for v1 or `RecursiveStory` for v2. Create and save a separate value:

```swift
let next = try StoryV3(lifting: original)
let newBytes = try JSONEncoder().encode(next)
let copy = try JSONDecoder().decode(StoryV3.self, from: newBytes)
```

Every message becomes answer text with no question. Titles, content, claim selection, order, empty strings, absent slots, roles and targets survive. V1 uses the [v2 lift](RecursiveStory.md) first. Each old integer path step becomes an argument step. Text explanations and notes become leaf answers, consuming the shared limits. V2 paths stay unchanged. A failed lift leaves the source usable. Never overwrite the original or downgrade implicitly. Keep editor keys and host identities out of the archive.

Run `swift test --package-path Examples/GardenQuestions` and `swift run --package-path Examples/GardenQuestions` from the checkout.

## Editing and reading

Open a `StoryV3Editor` and hold its keys for the life of that editing history. Use one-based argument, relation and adjunct steps. A null slot has no key. Restore the complete editor for undo, then give the host a new revision. A fresh import creates unrelated keys.

```swift
let editor = StoryV3Editor(copy)
let root = try editor.key(at: [])
let draft = try editor.settingQuestion("Which path is faster?", at: root)
let open = try draft.settingAnswer(nil, at: root)
```

Question and answer edits are independent. In this example, expose only the final snapshot. Neither distance measures speed. Retain the endpoints and measurements for inspection. Use the same operations on the key at `[.relation(1), .relation(1)]` to edit the map explanation alone.

An explained contrast has an order. Explained joint grounds may change order while retaining every participant and the same conclusion. To change direction, participants or selected claim, detach the explanation explicitly and review before replacing it. The editor remaps surviving targets and rejects dangling ones. The host still reviews changes in meaning.

The [garden desk](../Examples/GardenQuestions/Sources/GardenQuestions/Brief.swift) keeps reader requests separate from authoring commands. Its short view uses the same headline, question and answer lines as the individual reads. It promotes all qualifications with their paths. The detailed view traverses arguments, reasons and notes in order. The word budget counts whitespace-separated tokens, including the required qualifications. A shortfall reports the minimum for that view.

An answer proposal or reopened question invalidates old views. The desk marks the headline for review and withholds the memo. Editing a returned string never publishes a change. The in-memory revision token only protects this example session. A persistent host must bind each view to a document, immutable revision and access decision, and recheck those on use.
