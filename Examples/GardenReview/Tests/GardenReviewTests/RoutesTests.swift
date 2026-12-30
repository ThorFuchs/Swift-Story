import GardenReview
import Testing

@Test func fullGardenArchive() throws {
    let reopened = try Garden.roundTrip()
    #expect(try reopened.at([.relation(1), .relation(1), .adjunct(1)]).message == "If the north bridge closes, avoid North.")
}
