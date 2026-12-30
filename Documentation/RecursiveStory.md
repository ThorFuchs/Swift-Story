# Moving a garden story to v2

Keep the original v1 bytes. Decode them with `Story` or the optional strict `StoryJSON` adapter, then call `try RecursiveStory(lifting: original)`. Save a separate v2 archive with a Codable encoder. Reopen it as `RecursiveStory`. Both versions check their own version at every node. The v1 schema, adapter and editor continue to accept v1 only. The new reader uses Codable, with no strict JSON schema or patch support for v2. No downgrade or YAML reader is provided.

A distinct type keeps the v1 string slots source-compatible. The seven fields keep their meaning. Each present explanation and each adjunct's `story` now holds another complete value. Old text becomes a leaf message with empty title and content. Empty strings remain present, missing slots stay null. Support uses the one-based claim and all remaining arguments as a single joint premise. Contrast has two ordered endpoints. The one explanation slot cannot change either rule.

An omitted target applies to the adjunct owner. An explicit path descends from that owner through arguments or present explanations. Adjunct steps in targets are rejected to prevent self and mutual references. To annotate an aside, put the note inside its story. Legacy integer targets become argument steps.

All three child kinds spend the same 4,096-occurrence budget including the root and a maximum of 64 steps from it. Construction, conversion and decoding enforce both. Oversized lifts throw `Story.ValidationError.decodingSizeExceeded` or `.decodingDepthExceeded`. Keep using the v1 original in that case. Set a separate byte limit before decoding untrusted text.

See the [golden samples](../Tests/StoryTests/RecursiveStoryTests.swift). Run `swift run --package-path Examples/GardenReview` for an external Codable round trip including an exception within a reason behind another reason.

## Editing occurrences

Use `at(arguments: [2])` for legacy paths and `at([.relation(1), .adjunct(1)])` for typed paths. `visit` walks owner, arguments, reasons then asides. A missing explanation has a valid slot but no occurrence. `RecursiveEditor` keys live only in this history. Save the current path alongside a host document and immutable revision. Supply the loaded identity independently. Undo gets a new revision. Unidentified imports start unbound.

Call `settingMessage(_:at:)` on the key of a nested qualification or reason for a wording change. Replacing an entire explanation with `explaining(_:with:)` retires its keys. An explained contrast is ordered. Explained support permits reordering the same joint grounds with the same claim. To change participants or direction, explicitly detach the explanation with nil, edit, then review before supplying another. Surviving targets block removal of their occurrences. The host must review textual meaning even when keys survive.

## Asking a question

`fold(at:context:refine:mandatory:reduce:)` passes context down and returns typed results in postorder. Child paths and adjunct targets are absolute even for subtree queries. The caller chooses critical caveats. Only the external example knows the garden phrases, questions and conditions for adopting a draft. The fold never changes the source. Save the current document, revision, authorization generation and question alongside every proposal. Use a fresh revision after adoption.

## A two-minute briefing

The external [projection](../Examples/GardenReview/Sources/GardenReview/Brief.swift) reads the last authorized messages without running the reducer. Supply a current revision, entry, question, audience, line budget and editorial policy. A joint group occupies one line with all its paths. The short story keeps argument order, structure and claim. Its source map sends promoted qualifications back to their original depth. The budget counts propositions, not reading time. A required line that does not fit produces an explicit shortfall.

| Reader request | Stored answer | Full path |
| --- | --- | --- |
| Which walk for distance? | Take North for the shorter walk. | root |
| Show the detail. | North gate to pond, survey N. | argument 2 |
| Why? | Compare distances over the same garden section. | relation 1 |
| What could change it? | If the north bridge closes, avoid North. | relation 1 → relation 1 → adjunct 1 |

The surveyor also gets the task to time the North gate to pond segment. Neither view concludes that North is faster. Discard old projections after a change. Follow-ups require a fresh authorized source and the original revision.

## Revision safety

The example [review desk](../Examples/GardenReview/Sources/GardenReview/ReviewDesk.swift) serializes updates. A working snapshot includes the story plus external decisions. Content edits and undo advance the document revision. Evidence and permission changes advance a separate generation. The desk clears selection and the brief cache on every transition. It keeps local reducer results only for corresponding editor keys outside the dependency closure. Projections carry their sources and revision. Rebuild them even if the same wording survives.

| Change | Open or recompute | Reuse |
| --- | --- | --- |
| Shorter becomes faster in the rationale | Rationale, claim and decision | Both measurements |
| North value changes or is withdrawn | North, claim and decision | South |
| 3 minutes offered | North still needs kilometres | South |
| Reviewed North replacement R | Review before adopting, show the survey shared with South | South, without claiming independent corroboration |
| Bridge qualification lost | Access rule, comparison and decision | Both measurements |
| North permission expires | Block the briefing even at the same document revision | South |
| Caption only | Regenerate the view with the new stamp | All local answers |
| Question only | Claim and decision | Both measurements |
| External import or undo | Invalidate all bindings | No presumed correspondence |

Editing the memo alone has no effect. Submit the proposed words against the statement, reason or exception path and current revision. This opens review. Only an explicit approval of the fresh draft publishes an answer. Missing support never proves the opposite. The library checks addresses, structural edits and traversal. The host must authenticate sources, bind evidence to each occurrence, serialize unique revisions, choose required exceptions, enforce access on each read and review meaning. Already delivered text cannot be recalled.
