import Foundation
import Story
import StoryJSON

let decoder = JSONDecoder()
let encoder = JSONEncoder()
let strict = try StoryJSON()
for version in 1...3 {
    let source = try GardenArchive.fixture(version)
    let next: StoryV3
    switch try decoder.decode(GardenArchive.self, from: source) {
    case .v1(let old):
        guard try strict.decode(source) == old, try strict.decode(strict.encode(old)) == old else {
            throw GardenArchive.Failure.mismatch
        }
        next = try StoryV3(lifting: old)
    case .v2(let old):
        next = try StoryV3(lifting: old)
    case .v3(let current):
        next = current
    }
    let copy = try decoder.decode(StoryV3.self, from: encoder.encode(next))
    guard copy == next, try GardenArchive.fixture(version) == source else { throw GardenArchive.Failure.mismatch }
    print("v\(version) → v3", copy.title, copy.question ?? "(no question)", copy.answer ?? "Open")
}
