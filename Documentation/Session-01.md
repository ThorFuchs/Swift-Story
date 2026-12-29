# ST01 · Stable references across editing

Work in Swift-Story on `codex/st01-occurrences`. Read [the guide](AgentDeveloperKit.md) and the existing tests. Start with a baseline build. Check the public API from a small standalone SwiftPM client. Keep these tests runnable without a network connection.

A reader can encounter the same observation twice. Moving the first occurrence must preserve a note attached to the second. Build a narrow editing helper outside the immutable seven-field value. Give each working occurrence a stable local key. Recompute the one-based paths, selected claim and adjunct targets when a branch moves. Return a checked mapping from old occurrence to new path. Reject dangling targets, repeated identities, invalid arity, cycles and moves outside the owner. Never guess based on equal text.

## Acceptance

- Exercise two equal leaves in a nested contrast and a support group. Swap, insert and remove nodes. Show either the intended remapping or an explicit failure with the source value intact.
- Test root, depth and size limits at the untrusted decoding boundary. Document bounds and retain version 1 decoding for valid existing data. Verify a deterministic golden fixture and one malformed example.
- Keep layout and external data bindings outside Story. No new dependencies without a demonstrated need. Use generic sample data only.
- Run debug and release tests and the consumer. Provide a small diff, observed failures, commands and remaining gaps. No release or merge.
