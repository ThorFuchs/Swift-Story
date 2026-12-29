# Working on Swift Story

Read the [consumer guide](Documentation/AgentDeveloperKit.md), the current issue and [session brief](Documentation/Session-01.md). Check the working tree, branch and upstream before editing. Work from a clean topic branch dedicated to this issue. Keep local edits intact. Record the base commit and Swift toolchain. Use a focused PR for review.

Use Swift 6.2 or newer in Swift 6 mode. Run `swift test` and `swift test -c release`. Include an external consumer and negative cases when changing public contracts. State which commands actually ran and report skipped checks. Preserve decoding of valid version 1 examples. Add a migration and compatibility tests before changing a persisted format.

Keep the test suite deterministic. Use only synthetic or explicitly curated fixtures. No credentials, real workspaces, model traffic, publishing, release or automatic merge.

This repository is public. Use only self-contained examples, publicly accessible references and public package dependencies. Preserve the separation of authoring, addressing and rendering.
