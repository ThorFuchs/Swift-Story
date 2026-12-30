# Story v1 compatibility

[ST03](https://github.com/ThorFuchs/Swift-Story/issues/4) checks the public clients against [the ST01 and ST02 baseline](https://github.com/ThorFuchs/Swift-Story/tree/406500c4a1fac3a944b2d2e1115dc26705745a55). The [root tests](../Tests/StoryTests/DecodingTests.swift) and [adapter tests](../Adapters/StoryJSON/Tests/StoryJSONTests/StoryJSONTests.swift) already contain fixed v1 fixtures. The clients add checks for the lifetime of a [selection](AgentDeveloperKit.md#reopening-a-selection).

| Platform | Story | StoryJSON | Standalone clients |
| --- | --- | --- | --- |
| macOS 27.3 arm64 | 13 tests passed in each configuration | 7 tests passed in each configuration | Both ran in Debug and Release |
| Linux aarch64 musl | Debug cross-build | Debug cross-build | Both linked as static ELF executables, not run |
| iOS device arm64, minimum 18.0 | Debug and Release builds | Debug and Release builds | No runtime check |
| iOS Simulator arm64, minimum 18.0 | Debug and Release builds | Debug and Release builds | No runtime check |

Apple builds used Xcode 27.2 (27B48), Apple Swift 6.4.2 (swiftlang-6.4.2.1.9, clang-2100.4.1.1), Swift 6 mode and SDKs 27.2 on macOS build 26C5035r. Both iOS destinations were compiled with SwiftPM. The sample executables are host clients.

The root and [Consumer](../Examples/Consumer/) have no external dependencies. The [adapter](../Adapters/StoryJSON/Package.resolved) and [JSONConsumer](../Examples/JSONConsumer/Package.resolved) resolved [Swift-JSON 2.2.0](https://github.com/ThorFuchs/Swift-JSON/tree/1423940e2651737b601f52d991e07546a9546650) at `1423940e2651737b601f52d991e07546a9546650` using their lockfiles and a local Git mirror.

## Repeat the runtime checks

Run from the root with the [offline mirror](../Adapters/StoryJSON/README.md#run-locally) configured for both packages that use Swift-JSON. Repeat these commands on a native Linux host with Swift Testing to close the runtime gap.

```sh
swift test
swift test -c release
swift test --package-path Adapters/StoryJSON --jobs 4 --disable-automatic-resolution
swift test --package-path Adapters/StoryJSON --jobs 4 -c release --disable-automatic-resolution
swift run --package-path Examples/Consumer
swift run --package-path Examples/Consumer -c release
swift run --package-path Examples/JSONConsumer --disable-automatic-resolution --jobs 4
swift run --package-path Examples/JSONConsumer --disable-automatic-resolution --jobs 4 -c release
```

[Consumer](../Examples/Consumer/Sources/Consumer/main.swift) checks that a key from before a Codable round trip is rejected. [JSONConsumer](../Examples/JSONConsumer/Sources/JSONConsumer/GardenSelection.swift) checks an exact rebind, the same path under a different parent, a foreign document, and a failed two-operation patch. The failed patch preserves the revision, selection, keys and story. A successful external import advances the revision and clears the selection. Both executables use preconditions in Debug and Release.

## Cross-builds

Use `swift build` at the root and with `--package-path Adapters/StoryJSON --disable-automatic-resolution`. Give each package and destination a separate `--scratch-path`.

- For Apple targets, pass `--sdk "$(xcrun --sdk iphoneos --show-sdk-path)" --triple arm64-apple-ios18.0` or `--sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" --triple arm64-apple-ios18.0-simulator`. Repeat with `-c release`.
- For Linux, the Swift.org 6.4.2 release toolchain used `--swift-sdk swift-6.4.0-RELEASE_static-linux-0.1.0 --triple aarch64-swift-linux-musl` for both libraries and both client packages. The static SDK lacks the `Testing` module, so adding `--build-tests` failed in both test targets. No local Linux runtime was available to execute the clients or the v1 fixtures.

## Garden reading view

[ST04](https://github.com/ThorFuchs/Swift-Story/issues/6) extends [the ST03 snapshot](https://github.com/ThorFuchs/Swift-Story/tree/4ea12710e606eb3b4ee4bf07730cb1605c121eda). Run `swift run --package-path Examples/Consumer` offline. Both clients use the same [garden checks](../Examples/Consumer/Sources/GardenExample/GardenWalk.swift). The host prints Markdown followed by a separate source map. Lines count from the heading, including the blank line. Each path is one-based and belongs to the named document and immutable revision.

```markdown
# Garden

- East — Bench. Rest here. Watch the pond.
- West — Bench. Rest here. Listen to the oaks.
- Both walks offer shade.
- Return to East — Bench. Rest here.
```

```text
Source map
garden@6
line 3 -> [2, 3]
line 4 -> [1, 2]
line 5 -> [2, 3] + [1, 2]
line 6 -> [2, 3]
```

The [host](../Examples/Consumer/Sources/GardenExample/GardenGuide.swift) keeps a selection, two notes and an ordered pair of summary targets. The [renderer](../Examples/Consumer/Sources/GardenExample/Reading.swift) records the source of each line as it writes it. This example uses single-line, Markdown-safe garden text. The map applies only to this projection.

| Revision | Edit | East bench | West bench |
| --- | --- | --- | --- |
| 1 | Start | `[1, 2]` | `[2, 2]` |
| 2 | Swap walks | `[2, 2]` | `[1, 2]` |
| 3 | Insert a rose | `[2, 3]` | `[1, 2]` |
| 4–5 | Remove East bench, then insert an equal copy | unresolved | `[1, 2]` |
| 6 | Restore the complete revision 3 editor and notes as a new revision | `[2, 3]` | `[1, 2]` |
| 7 | Import an empty external patch in JSONConsumer | unresolved | unresolved |

The summary retains both slots when one is unresolved. The client stores each current target path with the note text, selection, document ID and revision outside Story v1. A trusted reopen binds those paths to fresh keys only for the exact snapshot. A missing identity, a foreign document, a stale revision or a broken path prevents rebinding. Revisions 3, 5 and 6 have equal Story values. Content alone cannot recover their bindings.

The [adapter client](../Examples/JSONConsumer/Sources/JSONConsumer/GardenSelection.swift) also stages a title change followed by a dangling target. Rejecting that patch preserves revision 6, keys, selection, notes, Markdown and source map. The successful import at revision 7 invalidates every old key even though the text is unchanged.

### ST04 verification

The [eight commands above](#repeat-the-runtime-checks) ran on macOS 27.3 arm64 with Xcode 27.2 (27B48) and Apple Swift 6.4.2 in Swift 6 mode. Story passed 13/13 tests and StoryJSON passed 7/7 in each configuration. All four client runs produced byte-identical output. JSONConsumer now uses the local GardenExample product in Examples/Consumer. Both Swift-JSON checkouts matched the locked 2.2.0 revision above.

For **native Linux**, run the same eight commands on Linux with Swift 6.2 or newer, Swift Testing and the offline mirror. No local Linux runtime was available for ST04. The earlier iOS builds in the ST03 table were not repeated.

The separate Linux **Debug cross-builds** produced two statically linked aarch64 ELF executables with Swift.org 6.4.2-RELEASE. Neither binary ran locally. To repeat from the repository root, use the static Linux SDK.

```sh
swift build --package-path Examples/Consumer --scratch-path .build/linux-core \
  --swift-sdk swift-6.4.0-RELEASE_static-linux-0.1.0 --triple aarch64-swift-linux-musl --jobs 2
swift build --package-path Examples/JSONConsumer --disable-automatic-resolution --scratch-path .build/linux-json \
  --swift-sdk swift-6.4.0-RELEASE_static-linux-0.1.0 --triple aarch64-swift-linux-musl --jobs 2
```
