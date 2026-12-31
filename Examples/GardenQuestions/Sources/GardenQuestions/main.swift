import Foundation
import Story

let comparison = try Garden.comparison()
let bytes = try JSONEncoder().encode(comparison)
let restored = try JSONDecoder().decode(StoryV3.self, from: bytes)
try Garden.checkQuestions(restored)
guard restored == comparison else { throw Garden.Failure.unexpectedArchive }
for path: StoryPath in [[], [.relation(1)], [.relation(1), .relation(1)]] {
    let node = try restored.at(path)
    print(node.question ?? "", node.answer ?? "Open")
}

var desk = GardenDesk(restored)
let brief = try desk.read(.brief, words: 40)
print(brief.lines.map(\.text).joined(separator: " "))
try desk.ask("Which path is faster?")
let revised = try desk.read(.brief, words: 40)
print(revised.lines.map(\.text).joined(separator: " "))
guard desk.editor.story.arguments == comparison.arguments, desk.editor.story.answer == nil else {
    throw Garden.Failure.unexpectedArchive
}
