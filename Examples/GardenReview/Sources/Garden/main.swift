import GardenReview

let garden = try Garden.roundTrip()
print("Reopened v2", garden.title)
try Garden.checkEditing()
try Garden.showDrafts()
try Garden.showBrief()
try Garden.showReview()
try Garden.replay()
