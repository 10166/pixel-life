import Foundation
import PixelArt
import WorldCore

func testRiverStories() throws {
    var town = World(seed:1206)
    try check(RiverStory(.rain,in:town).pages.count == 1 && RiverStory(.lightning,in:town).pages.isEmpty &&
              RiverStory(.stars,in:town).pages.isEmpty,"empty histories must not invent acts")
    town.perform(Cast(.rain,tile:2))
    for _ in 0..<3 { town.perform(Cast(.bolt,tile:14)) }
    while town.day < 100 { town.step(override:.rain) }
    while town.era < .electric && town.day < 320 { town.step() }
    town.perform(Cast(.bolt,tile:14))
    let meadow = RiverStory(.rain,in:town)
    let sparks = RiverStory(.lightning,in:town)
    try check(meadow.pages.contains { $0.entry.ceremony == .ribbon && $0.entry.kind == .festival } &&
              meadow.pages.contains { $0.entry.kind == .route && $0.entry.route == .pasture } &&
              meadow.note.contains("四季换牧"),"a spring ribbon follows the choice of pasture")
    try check(sparks.pages.contains { $0.entry.project == .conductors } &&
              sparks.pages.contains { $0.entry.ceremony == .grid } &&
              sparks.pages.contains { $0.entry.placeCustom == .light },"the sourced lightning sequence")
    while !town.hasLaunched && town.day < 430 { town.step() }
    try check(RiverStory(.stars,in:town).pages.count == 1,"no meteor before the player's decision")
    town.perform(Cast(.meteor,tile:17,held:1.5))
    for _ in 0..<Disaster.recovery { town.step() }
    town.perform(Cast(.rain,tile:8))
    while town.encounter(.star) == nil && town.day < 410 { town.step() }
    let meadowAgain = RiverStory(.rain,in:town,epoch:1)
    let banks = RiverStory(.rain,in:town)
    try check(meadowAgain.pages.map(\.id) == meadow.pages.map(\.id) &&
              banks.pages.allSatisfy { $0.entry.epoch == 2 } && banks.note.contains("沿河耕作"),"dates do not migrate between epochs")
    let sky = RiverStory(.stars,in:town)
    try check(sky.pages.first?.entry.kind == .launch && sky.pages.last?.entry.meeting == .star &&
              sky.pages.contains { $0.entry.ceremony == .firstStar } && sky.pages.contains { $0.entry.kind == .signal },
              "an answer must come after the first launch")
    let before = town
    var count = 0
    for play in [meadow,sparks,banks,sky] {
        let ids = play.pages.map(\.id)
        try check(play.pages.count <= 8 && ids.sorted() == ids && Set(ids).count == ids.count &&
                  play.pages.allSatisfy { town.journal.contains($0.entry) },"only ordered, existing events can appear")
        for page in play.pages {
            var stage = Retelling(page.entry,in:town,width:2880)
            let viewport = Viewport(artWidth:2880,sky:24)
            let lens = LensProjection(width:2880,points:804,center:stage.center,zoom:3)
            var painter = Strip()
            for time in [0.13,page.duration*0.6,page.duration-0.1,0.13] {
                let (state,local) = stage.frame(at:time,in:town,width:2880)
                var second = Retelling(page.entry,in:town,width:2880)
                let other = second.frame(at:time,in:town,width:2880)
                let a = painter.paintLens(state,in:viewport,input:local,camera:lens)
                let b = painter.paintLens(other.0,in:viewport,input:other.1,camera:lens)
                try check(a.pixels == b.pixels && state == other.0,"seeking should match a fresh film at the same time")
                count += 1
            }
        }
    }
    try check(town == before,"replaying an event advanced the town")
    let pinned = RiverAct.allCases.map { RiverStory($0,in:town).pages.map(\.id) }
    for i in 0..<630 { town.perform(Cast(.wind,tile:i%24)) }
    try check(pinned == RiverAct.allCases.map { RiverStory($0,in:town).pages.map(\.id) } &&
              town.journal.count == 512 && town.memories.count == 32 && town.isConsistent,"survive a saturated journal")
    let encoder = PropertyListEncoder()
    encoder.outputFormat = .binary
    let roundTrip = try SaveStore.decode(encoder.encode(GameFile(world:town)))
    try check(roundTrip.world == town,"a film can be reconstructed from the ordinary v1 save")
    print("PASS  three sourced histories, two rain choices, saturation and \(count) exact seek comparisons")
}
