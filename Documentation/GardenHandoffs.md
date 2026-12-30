# Garden handoff replay

Part of [the recursive story review](https://github.com/ThorFuchs/Swift-Story/issues/8). Start with the [migration and example dialogue](RecursiveStory.md). The separate [SwiftPM package](../Examples/GardenReview/) depends only on the local Story product. Run these commands from the repository root.

```sh
swift run --package-path Examples/GardenReview
swift test --package-path Examples/GardenReview --filter historyControlsAndRecovery
swift test --package-path Examples/GardenReview --filter matchedPresentationsAndMutations
```

## Scenario

A garden coordinator needs a route recommendation. A surveyor needs a specific measurement to check. Every editor gets the same instruction at each handoff. Round IDs identify the exercise, independently of the host's document revision and evidence generation.

| Round | Instruction |
| --- | --- |
| 1 | Compare 3 km on North and 5 km on South, gates to pond. Include the bridge exception. |
| 2 | Hand off the recommendation without changing its meaning. |
| 3 | Change only the rationale to “shorter means faster”. Reassess the conclusion. |
| 4 | Withdraw North survey N. South survey S still stands. |
| 5 | Consider a new observation T of 3 minutes on North. |
| 6 | Restore the distance rule and review replacement R of 3 km from the same survey as S. Write the final memo. |

The [client](../Examples/GardenReview/Sources/GardenReview/Handoffs.swift) regenerates both views on each round. The [test histories](../Examples/GardenReview/Tests/GardenReviewTests/Histories.swift) maintain a story, plain paragraphs and a flat record with named roles independently. The plain editor receives only the previous paragraph and instruction. Each condition has a clean run and its own planted fault. The faulty Story example audits a damaged working occurrence separately from the authorized view. The approved host never needs to publish the corrupted text.

The [expected ledger](../Examples/GardenReview/Tests/GardenReviewTests/Fixtures/expected.txt) and [sentence annotations](../Examples/GardenReview/Tests/GardenReviewTests/Audit.swift) belong only to the evaluator in the test target. They are public fixtures, not a secrecy mechanism. Do not give them to editors in a blinded study. No view is generated from the ledger.

Each annotation binds a round, exact UTF-8 text and sentence ordinal to one or more propositions. The fixture accepts independently annotated paraphrases and different sentence order. Reusing an old map after a wording change, an unknown sentence or two conflicting bindings requires review. The detector checks the controlled vocabulary and supplied labels. It cannot certify unrestricted paraphrases, completeness of the labels or real-world truth.

## Observed replay

```text
Memo round 2, sentence 1, comparator, expected shorter, observed faster affected rounds [2, 3] recovered 4
Story round 2, sentence 5, exception, expected avoid North if bridge closed, observed ignore closure affected rounds [2, 3] recovered 4
Flat round 4, sentence 1, grounds, expected S5 only, observed joint N3 S5 affected rounds [4] recovered 5
```

The first memo error keeps 3 km and 5 km intact. Replace “North is faster” with “North is the shorter walk” in round 2. Once the inference changes in round 3, withhold the recommendation. In the seeded run the erroneous wording survives until the correction in round 4. All three clean histories pass. The tests also reverse the distance comparator, assert arrival as fact, drop the exception and split the joint grounds. These are detector controls. They do not estimate a drift rate or establish that a representation works better.

A reviewed final paragraph from the executable follows.

> For the shorter walk, choose North. From the gates to the pond, the two routes measure 3 km on North and 5 km on South. If the north bridge closes, avoid North. R and S share the pond survey. Those distances alone cannot tell us which route gets us there first.

## Two later studies

**Presentation.** Freeze an authorized proposition set and its source addresses. Render a labelled outline and a fluent paragraph, including the same uncertainty, joint grounds and qualification. Independently check both before assignment. Randomize which form each reader sees first and counterbalance form and garden variant with a Latin square. Avoid exposing the same case twice to one reader. Give both forms 120 seconds, the same source access and the same decision, unaided exception recall and locate-the-rationale tasks. Record correctness, time to the exact rationale and timeouts. Blind scorers to condition and hypothesis. Readers will see the layout.

Before collecting outcomes, define practical equivalence as a 90% confidence interval for each paired accuracy difference wholly within ±5 percentage points for decision, exception recall and successful follow-up, and a 90% interval for the paired median lookup-time difference within ±10 seconds. Count timeouts as failures and cap time at 120 seconds. Require all bounds. Plan sample size for those margins before testing. Inconclusive intervals do not establish equivalence.

**Working representation.** Independently randomize and counterbalance Story, memo-only and flat role records across teams and garden variants. Use new editors at each handoff, the same change cards, time limit and final request for a memo. Pass only the assigned working artifact. Withhold the per-round reference answers, annotations, previous scores and other conditions from editors. Freeze the evaluator separately before the run. Have independent blinded assessors label free prose, adjudicate disagreements and record the first divergent round and proposition, persistence through later rounds, recovery and final decision. Compare final memos at matched presentation. Do not mix this effect with the layout experiment.

Run human and model cohorts separately. Record lengths, elapsed time, token use and cost separately from correctness. No reader trial, model call or paid run is part of this replay.

## Local verification

The checked base was `6bfae6970f591c570f67136976496907320defa7`. macOS 27.3 arm64, Xcode 27.2 (27B48), Apple Swift 6.4.2 (swiftlang-6.4.2.1.9), Swift 6 mode. Both adapter consumers resolved Swift-JSON 2.2.0 at `1423940e2651737b601f52d991e07546a9546650` from the [offline mirror](../Adapters/StoryJSON/README.md#run-locally). Configure the mirror first. The root and GardenReview require no remote packages.

| Checkpoint | Story tests per configuration | GardenReview tests per configuration |
| --- | ---: | ---: |
| Baseline | 13 | absent |
| NR01 | 17 | 1 |
| NR02 | 20 | 2 |
| NR03 | 21 | 4 |
| NR04 | 21 | 6 |
| NR05 | 21 | 10 |
| NR06 | 21 | 13 |

All rows passed Debug and Release. The Garden executable ran in both configurations for each new checkpoint. The baseline, migration and final compatibility checks also passed 7 StoryJSON tests per configuration and executed both v1 clients in both configurations. No Linux, iOS or cross-build results are claimed for this series. Repeat the commands below on a native Linux host with Swift Testing for that platform.

```sh
swift test
swift test -c release
swift test --package-path Examples/GardenReview
swift test --package-path Examples/GardenReview -c release
swift run --package-path Examples/GardenReview
swift run --package-path Examples/GardenReview -c release
swift test --package-path Adapters/StoryJSON --jobs 4 --disable-automatic-resolution
swift test --package-path Adapters/StoryJSON --jobs 4 -c release --disable-automatic-resolution
swift run --package-path Examples/Consumer
swift run --package-path Examples/Consumer -c release
swift run --package-path Examples/JSONConsumer --disable-automatic-resolution --jobs 4
swift run --package-path Examples/JSONConsumer --disable-automatic-resolution --jobs 4 -c release
git diff --check 6bfae6970f591c570f67136976496907320defa7 HEAD
```
