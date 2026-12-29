# Story v1 compatibility

[ST03](https://github.com/ThorFuchs/Swift-Story/issues/4) checks the public clients against [the ST01 and ST02 baseline](https://github.com/ThorFuchs/Swift-Story/tree/406500c4a1fac3a944b2d2e1115dc26705745a55). The [root tests](../Tests/StoryTests/DecodingTests.swift) and [adapter tests](../Adapters/StoryJSON/Tests/StoryJSONTests.swift) already contain fixed v1 fixtures. The clients add checks for the lifetime of a [selection](AgentDeveloperKit.md#reopening-a-selection).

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
