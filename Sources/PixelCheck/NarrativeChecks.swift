import Foundation
import PixelArt
import WorldCore

func testIllustrations() throws {
    var live = World(seed:1206)
    for _ in 0..<8400 { live.step() }
    let old = live
    var painter = Strip()
    let v = Viewport(width:1000,band:20)
    var variants = Set<String>()
    for legend in Legend.book {
        for era in Era.allCases {
            for fork in [false,true] {
                let chapter = legend.text(in:era,changed:fork)
                try check(variants.insert(chapter).inserted && !chapter.isEmpty,"unique chapter text")
                let w = live.illustrating(legend.id,era:era,changed:fork)
                let place = legend.location(in:w,changed:fork)
                try check((0..<24).contains(place) && w.era == era && w.isConsistent,"illustrated chapter context")
                let hour = Light(hour:legend.localHour-12+24*World.center(place))
                try check(abs(hour.local(at:World.center(place))-legend.localHour) < 0.001 ||
                          (legend.localHour == 0 && hour.local(at:World.center(place)) > 23.999),"story local clock")
                for t in [0.1,1.45,4.37,7.9] {
                    var input = SceneInput(time:t,light:hour)
                    input.showMoon = false
                    input.showSun = false
                    input.closeUp = true
                    input.vignette = Vignette(legend.id,world:w,time:t,changed:fork,preview:true)
                    input.bell = BellPulse(at:World.center(place),age:t,orbital:era == .orbital)
                    let frame = painter.paint(w,in:v,input:input)
                    try check(frame.pixels.prefix(v.width*v.sky).allSatisfy { $0 == 0 },"story extends outside band")
                }
            }
        }
    }
    try check(variants.count == 144 && live == old,"all chapters run on presentation copies")
    // Exercise the same compositor and cache across both story branches.
    // The lost footbridge is real and leaves no gap in the later stone span.
    let clear = SceneInput(time:3.9)
    for era in [Era.village,.kingdom,.electric] {
        let first = live.illustrating(1,era:era)
        let flood = live.illustrating(1,era:era,changed:true)
        let before = painter.paint(first,in:v,input:clear)
        let after = painter.paint(flood,in:v,input:clear)
        let x = Int(World.center(World.fordTile)*Double(v.width))
        let crossingA = before.crop(x-25,0,50,14)
        let crossingB = after.crop(x-25,0,50,14)
        try check((crossingA.pixels != crossingB.pixels) == (era == .village),"ferry branch changed the wrong era")
        try check(painter.paint(first,in:v,input:clear).pixels == before.pixels,"branch leaked into another timeline")
    }
    for changed in [true,false] {
        let w = live.illustrating(0,era:.village,changed:changed)
        var story = clear
        let site = Legend.book[0].location(in:w,changed:changed)
        let x = Int(World.center(site)*Double(v.width))
        story.vignette = Vignette(0,world:w,time:1.4)
        let perched = painter.paint(w,in:v,input:story).crop(x,19,45,20)
        story.vignette = Vignette(0,world:w,time:4.2)
        let gone = painter.paint(w,in:v,input:story).crop(x,19,45,20)
        try check(perched.pixels != gone.pixels,"sparrow did not perch on the bell")
    }
    let opening = live.journal.first { $0.kind == .origin }!
    let openingFood = live.recalling(opening).food
    let first = live.journal.first { $0.project == .knots }!
    let originalCamp = live.tiles[first.tile].name
    try check(live.captured(first) && live.recalling(first).economy.known.contains(.knots),"craft captured on the day it was learned")
    for i in 0..<64 { live.perform(Cast(.bolt,tile:i%20)) }
    try check(live.memories.count == 32 && live.memories.contains { $0.id == opening.frameID },
              "repeated input overwrote a protected era frame")
    try check(!live.captured(first) && live.recalling(first).day == first.day &&
              live.recalling(first).economy.known.contains(.knots) && live.recalling(opening).food == openingFood,
              "a displaced scene keeps its date and completed research")
    try check(live.tiles[7].name == "雷丘" && live.name(at:opening) == "东渡口" &&
              live.name(at:first) == originalCamp,"new place names do not rewrite history")
    let strike = live.journal.last { $0.cast?.spell == .bolt }!
    let past = live.recalling(strike)
    try check(past.tiles[strike.tile].fire > 0 && past.tick == strike.tick,"miracle captured after impact")
    live.perform(Cast(.shield,tile:3))
    let keepsake = Legend.book[live.localLegend].keepsake
    live.perform(Cast(.meteor,tile:17,held:1.7))
    try check(live.relic?.name == keepsake,"an object under protection survives")
    for _ in 0..<602 { live.step() }
    try check(live.journal.contains { $0.kind == .discovery && $0.title.contains(keepsake) },"newcomers discover the protected story")
    print("PASS  72 canonical and 72 alternate chapters, local lighting, bounded memories and protected keepsakes")
}

func testVisualMiracles() throws {
    var painter = Strip()
    let world = World.showcase(.electric,population:48)
    for h in [20,28,36] {
        let view = Viewport(width:1010,band:h)
        for spell in Spell.allCases {
            for x in [0,12,23] {
                let cast = Cast(spell,tile:x,held:1.5)
                let echo = SpellEcho(cast,at:0,conducted:true,contained:true)
                for f in [0.0,0.2,0.5,0.96,1.1] {
                    var state = SceneInput(time:echo.duration*f)
                    state.showMoon = false
                    state.showSun = false
                    state.spells = [echo]
                    let art = painter.paint(world,in:view,input:state)
                    try check(!art.pixels.prefix(view.sky*view.width).contains { $0 != 0 },"contained spell escaped band")
                    if f > 1 {
                        state.spells = []
                        let clear = painter.paint(world,in:view,input:state)
                        try check(art.pixels == clear.pixels,"expired marker still visible")
                    }
                }
            }
        }
    }
    print("PASS  contained miracles and expiry, both edges and all sizes")
}

func testCustoms() throws {
    var plain = World(seed:1206)
    plain.perform(Cast(.rain,tile:8))
    try check(!plain.ribbon,"a river irrigation should not start a pasture tradition")
    var town = World(seed:1206)
    town.perform(Cast(.rain,tile:2))
    guard let first = town.journal.last, first.ceremony == .ribbon else {
        throw CheckFailure(text:"missing first ribbon")
    }
    try check(town.people.contains { $0.child && World.tile(at:$0.target) == 3 } &&
              town.flock.allSatisfy { World.tile(at:$0.target) == 3 },"children and sheep head to the willow")
    for _ in 0..<(World.ticksPerDay*100) { town.step(override:.rain) }
    let rites = town.journal.filter { $0.ceremony == .ribbon }
    try check(rites.count == 2 && rites[1].cause == first.id && rites[1].day == 97,
              "spring custom must happen once per year and link back to the first rain")
    var city = World.showcase(.electric)
    for _ in 0..<3 { city.perform(Cast(.bolt,tile:12)) }
    for _ in 0..<36_000 where !city.economy.protected { city.step(override:.clear) }
    try check(city.economy.protected && city.conductorTile == 12, "research follows the player's repeated strikes")
    for _ in 0..<2_000 { city.step(override:.storm) }
    try check(city.journal.contains { $0.ceremony == .grid && $0.cause != nil },"a storm lights a researched power grid")
    var painter = Strip()
    for band in [20,28,36] {
        let port = Viewport(width:1440,band:band)
        let rod = LightningAnchor(city,width:port.width,tile:10)
        try check(rod.x > Int(Double(port.width)*World.center(12)) && rod.y == 39,
                  "strike follows the actual mast rather than a nearby roof")
        for event in [Ceremony.grid,.ribbon,.forecast,.reception] {
            for age in [0.15,2.2,3.0,4.55,7.6] {
                var input = SceneInput(time:age)
                input.showSun = false
                input.showMoon = false
                input.ceremony = CeremonyFrame(event,age:age)
                if event == .grid { input.spells = [SpellEcho(Cast(.bolt,tile:10),at:0,conducted:true,contained:true)] }
                if let actor = input.ceremony?.actor(in:city) {
                    let street = StreetLayout(city,width:port.width,selected:actor,ceremony:input.ceremony)
                    let x = Double(street.people[actor])/Double(port.width)
                    let tile = event == .ribbon ? 3 : World.launchTile
                    try check(abs(x-World.center(tile)) < 0.045 && street.actor == actor &&
                              street.nearest(to:x) == actor && street.visible.filter({ $0 == actor }).count == 1,
                              "ritual actor is drawn and can be selected exactly once")
                    input.street = street
                }
                let picture = painter.paint(city,in:port,input:input)
                try check(picture.pixels.prefix(port.width*port.sky).allSatisfy { $0 == 0 },"festival exceeded bounds")
                if event == .grid && age == 0.15 {
                    try check(picture.read(rod.x,rod.y) != 0,"missing spark on the rod")
                }
            }
        }
    }
    for _ in 0..<140_000 where !city.hasLaunched { city.step() }
    for _ in 0..<2_000 where city.prediction == nil { city.step() }
    guard let next = city.prediction else { throw CheckFailure(text:"satellite did not report ahead") }
    let archive = try PropertyListEncoder().encode(GameFile(world:city))
    var copy = try SaveStore.decode(archive).world
    try check(city.isConsistent && next.day == city.day+1 && copy.prediction == next,"forecast persisted")
    for _ in 0..<450 where city.day < next.day { city.step(); copy.step() }
    try check(city.weather == next.weather && copy == city,"tomorrow matches the satellite forecast after restoring")
    var count = 0
    for _ in 0..<13_000 {
        let news = city.prediction
        city.step()
        if let news, city.day == news.day {
            try check(city.weather == news.weather,"the stored forecast was not honoured")
            count += 1
        }
    }
    try check(count >= 8 && city.journal.contains { $0.ceremony == .forecast },"an actionable, recurring forecast")
    city.perform(Cast(.meteor,tile:5,held:1.7))
    try check(city.prediction == nil,"extinction clears a pending forecast")
    print("PASS  first rain and returning spring, grid strike geometry, \(count+1) accurate in-game forecasts including a reload")
}

func testFamilies() throws {
    var w = World(seed:.max)
    let opening = w.journal[0]
    let head = w.people[0]
    let star = w.people[5]
    let bank = w.riverbank
    try check(head.name == "阿弥" && star.name == "小满" && star.stage == .child,"original households")
    let encoder = PropertyListEncoder()
    encoder.outputFormat = .binary
    var stages: Set<LifeStage> = [star.stage]
    var transitions = 0
    var hadFirstPass = false
    for _ in 0..<395 {
        let earlier = w.people
        for _ in 0..<World.ticksPerDay { w.step() }
        stages.insert(w.people[5].stage)
        try check(w.riverbank == bank && w.isConsistent && Set(w.people.map(\.name)).count == w.people.count,
                  "unique family names and safe slots")
        for p in earlier {
            let next = w.people[p.id]
            if next.name != p.name {
                transitions += 1
                try check(next.generation == p.generation+1 && next.family?.mentor == p.name &&
                          next.habit == p.habit && next.skill == p.skill && next.stage == .child &&
                          next.friend == p.friend,"new apprentice inherits the slot, craft and friendship")
                if p.id == 5 { hadFirstPass = true }
            }
        }
        if w.day%61 == 0 {
            let file = GameFile(world:w)
            let restored = try SaveStore.decode(encoder.encode(file))
            try check(restored == file && w.people == restored.world.people,"family survives a restart")
            w = restored.world
        }
    }
    try check(stages == [.child,.apprentice,.adult,.elder] && hadFirstPass && transitions>=48,
              "growth and succession over a civilization")
    try check(w.hasLaunched && w.recalling(opening).people[5] == star,"history cannot age in the background")
    try check(w.journal.contains(where: { $0.kind == .tradition && $0.title.contains("小满") }),
              "first apprentice recorded")
    guard let album = FamilyAlbum(w,household:5) else { throw CheckFailure(text:"no stargazer album") }
    try check(album.pages.first?.person == star && album.pages.last?.person == w.people[5] &&
              album.pages.count <= 33 && album.generations >= 2,"a real child and later apprentices")
    for person in w.people {
        guard let photos = FamilyAlbum(w,household:person.id) else { throw CheckFailure(text:"missing family") }
        let ticks = photos.pages.map(\.image.tick)
        try check(ticks == ticks.sorted() && Set(photos.pages.map(\.id)).count == photos.pages.count,
                  "chronological family snapshots")
        for photo in photos.pages {
            try check(photo.person.id == person.id && photo.person.skill == person.skill &&
                      photo.image.epoch == w.epoch && photo.image.people[person.id] == photo.person &&
                      photo.note.contains(photo.person.name) && photo.note.contains(photo.name),
                      "one authentic household per album")
            if let entry = photo.entry {
                try check(w.captured(entry) && w.recalling(entry).people[person.id] == photo.person,
                          "family snapshots must match their record")
            }
        }
    }
    try check(FamilyAlbum(w,household:48) == nil,"reject a non-existent household")
    let frozen = album.pages.map(\.image)
    for _ in 0..<45 { w.perform(Cast(.grow,tile:9)) }
    w.perform(Cast(.meteor,tile:6,held:1.5))
    try check(FamilyAlbum(w,household:0) == nil,"no household in the ashes")
    for _ in 0..<600 { w.step() }
    try check(album.pages.map(\.image) == frozen && album.pages.first?.person == star &&
              FamilyAlbum(w,household:0)?.pages.allSatisfy { $0.image.epoch == 2 } == true,
              "an open album cannot silently adopt a new family with the same name or id")
    try check(w.epoch == 2 && w.people.allSatisfy({ $0.generation == 1 }) &&
              w.people.contains(where: { $0.child && $0.job == .observe }) && w.isConsistent,
              "fresh households at the next dawn")
    print("PASS  family histories, all four life stages, \(transitions) successions, unchanged early memory")
}

func testWorkshop() throws {
    var names = Set<String>()
    for route in [Route.fields,.pasture] {
        var w = World(seed:1206)
        try check(w.state(of:.knots) == .inProgress && w.state(of:.conductors) == .waiting &&
                  w.state(of:.payload) == .future, "new workshop")
        if route == .fields { w.perform(Cast(.wind,tile:3)) }
        w.perform(Cast(.rain,tile:route == .fields ? 8 : 2))
        w.perform(Cast(.bolt,tile:World.fordTile))
        w.perform(Cast(.bolt,tile:World.fordTile))
        let opening = w
        var checkedTending = false
        var available = false
        for _ in 0..<450 where !w.hasLaunched {
            let before = w.economy.studying
            let completed = w.economy.known.count
            if let task = before {
                try check(w.state(of:task) == .inProgress && !w.report(on:task).isEmpty &&
                          task.prerequisites.allSatisfy(w.economy.known.contains),"project prerequisites and report")
            }
            if Technology.allCases.contains(where: { w.state(of:$0) == .available }) { available = true }
            for _ in 0..<World.ticksPerDay { w.step() }
            if w.economy.known.count > completed {
                guard let done = w.economy.known.last, let event = w.discovery(of:done) else {
                    throw CheckFailure(text:"new research has no historical context")
                }
                try check(before == done && w.state(of:done) == .learned && event.day == w.day &&
                          event.title.contains(done.label(in:w)) && event.project == done &&
                          event.era == w.recalling(event).era,"traceable research")
                if done == .tending {
                    try check(w.route == route && (route == .fields ? w.economy.harvests >= 2 : w.economy.migrations >= 2),
                              "two local harvests or two migrations")
                    checkedTending = true
                }
                if done == .conductors {
                    try check(event.cause == opening.economy.hazardIDs.last,"a lightning strike inspired the workshop")
                }
            }
        }
        for t in Technology.allCases {
            try check(w.state(of:t) == .learned && w.discovery(of:t) != nil && !w.clue(for:t).isEmpty &&
                      w.tiles.indices.contains(t.place(in:w)), "every craft leads to a place and day")
            names.insert(t.label(in:w))
        }
        let wind = route == .fields
        try check(w.hasLaunched && checkedTending && available && w.firstSignalWind == wind, "signal payload and automatic study")
        let saved = try PropertyListEncoder().encode(GameFile(world:w))
        w = try SaveStore.decode(saved).world
        try check(w.firstSignalWind == wind && w.isConsistent, "payload survives a reload")
        w.perform(Cast(.meteor,tile:13,held:1.5))
        for _ in 0..<600 { w.step() }
        try check(w.epoch == 2 && !w.alternateBell && w.discovery(of:.payload) == nil,
                  "the new workshop does not claim knowledge from the past")
        while w.day < 280 && !w.economy.known.contains(.electricity) { w.step() }
        guard let reply = w.journal.last(where: { $0.kind == .signal }) else {
            throw CheckFailure(text:"the next civilization lost the signal")
        }
        let heard = w.recalling(reply)
        try check(reply.ceremony == .reception && heard.listener?.lastEvent == reply.text &&
                  reply.cause == w.journal.first(where: { $0.kind == .launch })?.id,
                  "listener, desk and the correct satellite are linked")
        try check(reply.epoch == 2 && reply.changed == wind && reply.text.contains(wind ? "风声" : "羊铃") &&
                  reply.text.contains(wind ? w.farmerName : w.shepherdName) && w.recalling(reply).firstSignalWind == wind,
                  "a living resident recognizes the original satellite voice")
    }
    try check(names.count == Technology.allCases.count + 3, "both traditions have their own workshop")
    print("PASS  17 crafts, two subsistence paths, research history, changing a satellite message across two epochs")
}
func testCollection() throws {
    func impact(_ w: inout World, shield: Bool = false) throws {
        let old = w.collection
        if shield { w.perform(Cast(.shield,tile:3)) }
        w.perform(Cast(.meteor,tile:17,held:1.5))
        guard let relic = w.relic else { throw CheckFailure(text:"failed to leave an object") }
        try check(w.isConsistent && w.collection == old && w.disaster != nil,"a ruin cannot count as a find")
        for _ in 0..<600 { w.step() }
        try check(w.collection.last?.id == relic.item && w.isConsistent &&
                  w.find(relic.item)?.relic == relic && w.epoch == relic.epoch + 1,"record the new find at rebirth")
    }
    var seen = Set<Keepsake>(), silhouettes = Set<[Bool]>()
    for item in Keepsake.allCases {
        let icon = Raster.keepsake(item)
        try check(silhouettes.insert(icon.pixels.map { $0 != 0 }).inserted &&
                  icon.pixels.filter { $0 != 0 }.count > 60,"distinct art for \(item.name)")
        try check(Raster.vitrine(item,recovered:true).pixels != Raster.vitrine(item,recovered:false).pixels,
                  "two case states for \(item.name)")
    }
    for era in Era.allCases {
        var w = World.showcase(era,seed:1206,route:.pasture)
        let path = w.route
        try impact(&w)
        guard let relic = w.relic else { throw CheckFailure(text:"no relic") }
        try check(relic.item.origin == era && relic.route == path,"relic from the correct era and route")
        seen.insert(relic.item)
    }
    for seed in UInt64(0)..<2048 where seen.count < Keepsake.allCases.count {
        var w = World(seed:seed)
        let story = w.localLegend
        if seen.contains(where:{ $0.tale?.id == story }) { continue }
        try impact(&w,shield:true)
        guard let found = w.collection.last else { throw CheckFailure(text:"no find") }
        seen.insert(found.id)
        try check(found.id.tale?.id == story && w.localLegend == story &&
                  found.relic.tile == 3 && w.chapter(of:found.id)?.epoch == 1,"protected story links")
        try impact(&w,shield:true)
        try check(w.collection.count == 1 && w.collection[0].relic.epoch == 2 &&
                  w.collection[0].event > found.event,"repeat discoveries update instead of duplicating")
        let restored = try SaveStore.decode(PropertyListEncoder().encode(GameFile(world:w)))
        try check(restored.world == w,"catalogue round trip")
    }
    try check(seen == Set(Keepsake.allCases),"all 17 objects reachable")
    var w = World.showcase(.steam,seed:1206)
    try impact(&w)
    guard let original = w.find(.axle) else { throw CheckFailure(text:"missing the first axle") }
    for _ in 0..<16 { try impact(&w,shield:true) }
    if let record = w.journal.first(where:{ $0.id == original.event }) {
        try check(!w.captured(record) && w.recalling(record).relic == original.relic,"reconstruct erased discovery")
    } else { throw CheckFailure(text:"lost the journal too early") }
    for _ in 0..<100 { try impact(&w,shield:true) }
    try check(w.find(.axle) == original && !w.journal.contains { $0.id == original.event } &&
              w.collection.count == 2 && w.memories.count == 32 && w.journal.count == 512,
              "the collection must outlive the full journal without growing every epoch")
    print("PASS  17 distinct keepsakes, protected stories and provenance beyond 117 impacts")
    for i in w.tiles.indices {
        for _ in 0..<3 { w.perform(Cast(.grow,tile:i)) }
    }
    let names = w.tiles.compactMap { w.naming(of:$0.id) }
    try check(names.count == 24,"all inhabited places have a traceable name")
    for _ in 0..<600 { w.perform(Cast(.grow,tile:5)) }
    let last = Array(w.journal.suffix(96))
    try check(w.journal.count == 512 && last.allSatisfy { $0.cast?.spell == .grow } &&
              last.last!.id - last.first!.id == 95 && last.suffix(8).allSatisfy { w.captured($0) },
              "busy history must still admit recent casts and their images")
    let indexed = Dictionary(uniqueKeysWithValues:w.journal.map { ($0.id,$0) })
    for name in names {
        try check(indexed[name.id] == name,"forgot an active festival")
        var cause = name.cause
        for _ in 0..<3 {
            guard let id = cause, let prior = indexed[id] else { throw CheckFailure(text:"erased naming cause") }
            try check(prior.cast?.spell == .grow && prior.tile == name.tile,"wrong naming cause")
            cause = prior.cause
        }
    }
    let again = try SaveStore.decode(PropertyListEncoder().encode(GameFile(world:w)))
    try check(again.world == w && w.isConsistent,"round trip after saturating the journal")
    print("PASS  continuous 96 newest memories and 24 place names with all 72 causes after saturation")
}
func testPasture() throws {
    var poses = Set<HerdTask>(), returns = 0, recovered = false, cohorts = Set<Int>()
    for seed: UInt64 in 0..<24 {
        var w = World(seed:seed)
        guard let first = w.dog else { throw CheckFailure(text:"missing starting sheepdog") }
        cohorts.insert(first.coat)
        w.perform(Cast(.rain,tile:2))
        var last = first, copy: World?
        for i in 0..<12_000 {
            w.step(override:i < 300 ? .rain : .clear)
            guard let helper = w.dog else { throw CheckFailure(text:"missing sheepdog") }
            poses.insert(helper.task)
            try check(abs(helper.x-last.x) <= 0.00361 && helper.name == last.name,"dog movement is bounded")
            if helper.task == .escorting && !recovered {
                copy = try SaveStore.decode(PropertyListEncoder().encode(GameFile(world:w))).world
                recovered = true
            } else if copy != nil {
                copy?.step(override:i < 300 ? .rain : .clear)
                if i.isMultiple(of:200) {
                    try check(copy == w,"reload during a rescue must not change it")
                    copy = nil
                }
            }
            if helper.broughtHome > last.broughtHome {
                guard let id = last.escort else { throw CheckFailure(text:"reunion without a stray") }
                try check(last.task == .escorting && abs(w.flock[id].x-w.flock[0].x) <= 0.0211,
                          "only a completed trip counts")
            }
            last = helper
        }
        if last.broughtHome > 0 {
            returns += 1
            try check(w.journal.filter { $0.title == "一只也没有少" }.count == 1 &&
                      w.journal.contains { $0.id == last.firstReturn && $0.text.contains(last.name) },
                      "one reunion in the journal")
        }
        let subjects: [PastureAnimal] = [.dog] + w.flock.indices.map { .sheep($0) }
        for width in [320,445,1440,2560,5120] {
            for animal in subjects {
                let view = StreetLayout(w,width:width,animal:animal)
                guard let x = view.position(of:animal) else { throw CheckFailure(text:"missing animal in map") }
                try check(view.animals.contains(animal) && view.nearestAnimal(to:Double(x)/Double(width)) == animal,
                          "follow even the last lamb on a small screen")
            }
        }
        w.perform(Cast(.meteor,tile:13,held:1.5))
        try check(w.dog == nil,"a dog cannot live on a blank strip")
        for _ in 0..<600 { w.step() }
        try check(w.dog?.name != first.name && w.dog?.broughtHome == 0 && w.isConsistent,"a new flock with its own dog")
    }
    try check(cohorts.count == 3 && poses.count == 5 && recovered && returns > 0,"all coats and five tasks")
    let gait = Set((0..<8).map { Raster.dog(coat:0,phase:$0,running:true).pixels })
    try check(gait.count >= 6,"independent paw and tail motion")
    print("PASS  sheepdog follows, shelters, escorts and returns in \(returns)/24 runs, hit maps from 320–5120 px")
}
func testTourCamera() throws {
    var tour = RiverTour()
    var scene = SceneInput(time:0,light:Light(hour:14))
    var w = World(seed:1206)
    let original = w
    tour.observe(w,scene)
    try check(tour.shot?.tile == w.economy.campTile,"first shot should frame the camp")
    scene.time = 31
    tour.observe(w,scene,paused:true)
    try check(tour.changes == 1,"pausing holds the current scene")
    tour.observe(w,scene,skip:true,paused:true)
    try check(tour.shot?.subject == .dog && w == original,"a manual cut while paused must not advance time")
    w.perform(Cast(.rain,tile:2))
    scene.ceremony = CeremonyFrame(.ribbon,age:0.6)
    tour.observe(w,scene)
    try check(tour.shot?.tile == 3 && tour.shot?.event == w.economy.ribbonCause,"spring on the right tree")
    scene.ceremony = nil
    for _ in 0..<1000 { w.step() }
    scene.time += 15
    tour.observe(w,scene)
    try check(tour.shot?.tile == 2 && tour.shot?.event == w.journal.last { $0.kind == .route }?.id,
              "why the shepherd chose this field")
    for era in Era.allCases.dropFirst() {
        while w.era != era && w.day < 450 { w.step() }
        scene.time += 26
        tour.observe(w,scene)
        try check(tour.shot?.subject == .newAge && tour.shot?.title.contains(w.title) == true,
                  "first view of the new skyline")
        scene.time += 41
        if let rail = Rail(era:era) {
            scene.trainTime = rail.stationArrival-3.5
            tour.observe(w,scene)
            try check(tour.shot?.subject == .station && tour.shot?.tile == World.stationTile,"anticipate the next train")
        }
        let frozen = w
        for _ in 0..<12 {
            scene.time += 0.04
            tour.observe(w,scene,skip:true)
            let focus = tour.shot?.center(in:StreetLayout(w,width:1440)) ?? -1
            try check((0...1).contains(focus),"camera must stay within the map")
        }
        try check(w == frozen,"camera may never change a world")
    }
    while !w.hasLaunched && w.day < 450 { w.step() }
    tour.observe(w,scene)
    try check(tour.shot?.subject == .launch && tour.shot?.tile == World.launchTile,"real launch takes priority")
    for _ in 0..<3 { w.perform(Cast(.grow,tile:5)) }
    scene.time += 2
    scene.ceremony = CeremonyFrame(.custom,age:0.12,tile:5)
    tour.observe(w,scene)
    try check(tour.shot?.subject == .launch,"the wings must unfold even during a fair")
    for _ in 0..<3 { w.perform(Cast(.grow,tile:6)) }
    scene.time += 7
    tour.observe(w,scene)
    try check(tour.shot?.tile == 5,"the camera follows the performing site among similar festivals")
    scene.ceremony = nil
    w.perform(Cast(.meteor,tile:18,held:1.5))
    tour.observe(w,scene)
    try check(tour.shot?.subject == .impact && tour.shot?.tile == 18,"impact begins where the player aimed")
    for _ in 0..<120 { w.step() }
    tour.observe(w,scene)
    try check(tour.shot?.subject == .heritage && tour.shot?.tile == w.relic?.tile,"ruins remain at the launchpad")
    for _ in 0..<480 { w.step() }
    tour.observe(w,scene)
    try check(tour.shot?.title.contains("不落星") == true && tour.shot?.subject == .firstStar,
              "newcomers look up before the next tour")
    let arrival = tour.changes
    let site = tour.shot!.tile
    for frame in 1...168 {
        scene.time += 1.0/24
        scene.ceremony = CeremonyFrame(.firstStar,age:Double(frame)/24,tile:site)
        tour.observe(w,scene)
        try check(tour.shot?.subject == .firstStar && tour.changes == arrival,"duplicate cut lost the child")
    }
    print("PASS  live camera tour, spring, route, three station arrivals, orbital priority, ruins and reunion")
}
func testFairs() throws {
    let seed: UInt64 = 1206
    var test = World(seed:seed)
    let calendar = test.tiles.map { test.festivalDay(at:$0.id) }
    try check(Set(calendar).count == 24 && calendar.allSatisfy { (1...96).contains($0) },"unique annual days")
    let map = Viewport(artWidth:2136,sky:17)
    var painter = Strip()
    var seen = Set<[Ink]>()
    for spell in Spell.allCases {
        let rite = spell.custom, site = 10
        var w = World(seed:seed)
        let day = w.festivalDay(at:site)
        for _ in 0..<3 { w.perform(Cast(spell,tile:site)) }
        guard let origin = w.naming(of:site) else { throw CheckFailure(text:"missing fair") }
        try check(w.tiles[site].custom == rite && origin.ceremony == .custom && origin.text.contains(rite.festival),
                  "the third visit starts a local custom")
        var parent = origin.cause
        for _ in 0..<3 {
            guard let link = w.journal.first(where: { $0.id == parent }) else { throw CheckFailure(text:"partial miracle chain") }
            try check(link.cast?.spell == spell && link.tile == site,"explain the right place")
            parent = link.cause
        }
        let second = w
        for _ in 0..<(197*World.ticksPerDay) { w.step(override:.clear) }
        let fairs = w.journal.filter { $0.kind == .festival && $0.ceremony == .custom }
        try check(fairs.count >= 2 && fairs[1].day-fairs[0].day == 96 &&
                  fairs.allSatisfy { $0.cause == origin.id && ($0.day-1)%96+1 == day && $0.text.contains(rite.action) },
                  "a yearly celebration connected to its origin")
        let found = w.recalling(fairs[0])
        try check(w.isConsistent && found.tiles[site].custom == rite && found.daysToFestival(at:site) == 0,"calendar and recall")
        let old = second.recalling(origin)
        let camera = World.center(site)
        for t in [0.0,1.1,3.5,4.39,6.4,7.75] {
            var input = SceneInput(time:t,light:Light(hour:9))
            input.closeUp = true
            input.showSun = false
            input.showMoon = false
            input.ceremony = CeremonyFrame(.custom,age:t,tile:site)
            let frame = painter.paint(old,in:map,input:input)
            try check(frame.pixels.prefix(map.width*map.sky).allSatisfy { $0==0 },"fair entered the transparent sky")
            if t == 3.5 {
                let x = Int(camera*Double(map.width))
                try check(seen.insert(frame.crop(x-28,8,72,32).pixels).inserted,"two rites shared one pose")
            }
        }
        w.perform(Cast(.meteor,tile:14,held:1.5))
        for _ in 0..<600 { w.step() }
        try check(w.tiles[site].custom == rite && w.naming(of:site) == origin &&
                  w.festivalDay(at:site) == day,"the location remembers after regrowth")
    }
    for _ in 0..<2 { test.perform(Cast(.wind,tile:5)) }
    test.perform(Cast(.grow,tile:5))
    test.perform(Cast(.wind,tile:5))
    try check(test.naming(of:5) == nil && test.tiles[5].repeats == 1,"a different miracle breaks the streak")
    var crowd = World(seed:1206)
    for _ in 0..<(240*World.ticksPerDay) { crowd.step() }
    for tile in crowd.tiles.indices {
        for _ in 0..<3 { crowd.perform(Cast(.wind,tile:tile)) }
        let original = crowd
        let scene = CeremonyFrame(.custom,age:3.3,tile:tile)
        for width in [320,445,800,1440,2136,5120] {
            let audience = StreetLayout(crowd,width:width,ceremony:scene)
            guard let id = audience.actor else { throw CheckFailure(text:"no one to hold the string") }
            let actor = audience.people[id]
            let hit = audience.nearest(to:Double(actor)/Double(width))
            try check(hit == id && actor >= 10 && actor < width-39,"tap the kite flyer at either edge")
            let clear = audience.visible.filter { $0 != id }.allSatisfy { abs(audience.people[$0]-actor) >= 18 }
            let pasture = audience.animals.allSatisfy { abs((audience.position(of:$0) ?? 0)-actor) >= 18 }
            try check(clear && pasture && audience.nearestAnimal(to:Double(actor)/Double(width)) == nil,
                      "crowd and sheep must make room for the performer")
        }
        try check(original == crowd,"the festival cannot move actual residents")
    }
    print("PASS  six local fairs, all three original casts, inherited dates, 144 crowd layouts and hit tests")
}

func testMarkets() throws {
    let encoder = PropertyListEncoder()
    encoder.outputFormat = .binary
    var stalls = Set<[Bool]>()
    for era in Era.allCases {
        for wheat in [false,true] {
            let shop = Raster.market(era,wheat:wheat,phase:3)
            try check(stalls.insert(shop.pixels.map { $0 != 0 }).inserted,"market silhouettes need their own outline in \(era), wheat \(wheat)")
            if era != .camp {
                let lantern = Raster.market(era,wheat:wheat,trading:true,phase:3)
                try check(lantern.pixels != shop.pixels,"opening a stall lights a lamp")
            }
        }
    }
    for primary in [Route.pasture,.fields] {
        let first = primary == .pasture ? 2 : 8, other = primary == .pasture ? 9 : 2
        var world = World(seed:1206)
        world.perform(Cast(.rain,tile:first))
        while world.era == .camp && world.day < 20 { world.step() }
        try check(world.route == primary && world.economy.market == nil && world.marketSite == other,
                  "allow the first choice to stand")
        world.perform(Cast(.rain,tile:first))
        try check(world.economy.market == nil,"watering an established livelihood cannot start the other one")
        world.perform(Cast(.rain,tile:other))
        guard let job = world.economy.market,let firstRain = world.journal.first(where:{ $0.id == job.rain }) else {
            throw CheckFailure(text:"missing offer")
        }
        try check(job.tile == other && firstRain.cast?.spell == .rain && !job.open && job.work == 0,
                  "no free market when it rains")
        world.perform(Cast(.rain,tile:other))
        try check(world.economy.market == job,"a second shower cannot restart the same project")
        for _ in 0..<10 {
            for _ in 0..<World.ticksPerDay { world.step(override:.clear) }
            if world.economy.market?.work != 0 { break }
        }
        try check(world.economy.market?.work == 1,"an available worker can only contribute one shift per day")
        let incomplete = try SaveStore.decode(encoder.encode(GameFile(world:world)))
        try check(incomplete.world == world,"save unfinished work")
        world = incomplete.world
        for _ in 0..<10 {
            for _ in 0..<World.ticksPerDay { world.step(override:.clear) }
            if world.economy.market?.open == true { break }
        }
        guard let market = world.economy.market,let id = market.opening,
              let record = world.journal.first(where:{ $0.id == id }) else { throw CheckFailure(text:"market did not open") }
        try check(market.open && market.trades == 1 && market.trading(on:world.day) && record.cause == firstRain.id &&
                  world.recalling(record).economy.market == market && world.marketHint.contains(market.goods),
                  "a real merchant with a dated opening")
        var walked = false
        for _ in 0..<(12*World.ticksPerDay) {
            if world.people.contains(where:world.trader) { walked = true }
            world.step(override:.clear)
        }
        try check(walked && world.economy.market?.trades == 3 && world.route == primary,
                  "actual carrier, two deliveries six days apart and an unchanged route")
        while !world.hasLaunched && world.day < 560 { world.step() }
        try check(world.isConsistent && world.hasLaunched && world.economy.market?.trades ?? 0 > 40,
                  "an exchange must survive a full street rebuild")
        let again = try SaveStore.decode(encoder.encode(GameFile(world:world)))
        try check(again.world == world,"preserve trade records in orbit")
        world.perform(Cast(.meteor,tile:other,held:1.5))
        for _ in 0..<600 { world.step() }
        try check(world.epoch == 2 && world.economy.market == nil && world.isConsistent &&
                  world.journal.contains(where:{ $0.id == record.id }),"the next epoch inherits the history, not the shop")
    }
    var broken = World.showcase(.village,seed:3,route:.pasture,population:18)
    broken.perform(Cast(.rain,tile:9))
    broken.perform(Cast(.meteor,tile:9))
    for _ in 0..<World.ticksPerDay { broken.step(override:.clear) }
    try check(broken.economy.market?.work == 0,"damaged ground delays construction")
    broken.perform(Cast(.grow,tile:9))
    for _ in 0..<(3*World.ticksPerDay) { broken.step(override:.clear) }
    try check(broken.economy.market?.open == true,"vegetation lets the residents resume work")
    print("PASS  12 market outlines, two livelihood experiments, carriers, damaged ground, orbit, restart and renewal")
}


func testMeetings() throws {
    let cases: [(Meeting,Spell)] = [(.bread,.grow),(.ferry,.rain),(.school,.shield)]
    let seed = (0...100).map { World(seed:UInt64($0)) }.first(where:{ $0.localLegend == 5 })!
    var game = seed
    let encoder = PropertyListEncoder()
    encoder.outputFormat = .binary
    for (pair,spell) in cases {
        let site = pair.visitTile
        while game.era < pair.era && game.day < 285 { game.step(override:.clear) }
        try check(game.era == pair.era && game.encounter(pair) == nil,"premature encounter \(pair.title)")
        game.step(override:pair.weather)
        let original = game.nextID
        game.perform(Cast(spell,tile:site))
        guard let meet = game.encounter(pair) else { throw CheckFailure(text:"no encounter \(pair)") }
        try check(meet.cause == original+1 && meet.text == pair.text && meet.story == nil &&
                  meet.tile == pair.tile && game.captured(meet) && game.recalling(meet).era == game.era,
                  "contributing action and dated photograph")
        let stored = try SaveStore.decode(encoder.encode(GameFile(world:game)))
        try check(stored.world == game && stored.world.encounter(pair) == meet,"lost meeting in save")
        game.perform(Cast(spell,tile:site))
        try check(game.encounter(pair) == meet,"repeat within same epoch")
        var input = SceneInput(time:20)
        input.meeting = MeetingFrame(pair,age:0.8)
        var guide = RiverTour()
        guide.observe(game,input)
        try check(guide.shot?.tile == pair.tile && guide.shot?.event == meet.id,"guide missed \(pair.title)")
    }
    while !game.hasLaunched && game.day < 440 { game.step() }
    try check(game.hasLaunched && game.encounter(.star) == nil,"no prior star")
    game.perform(Cast(.meteor,tile:World.launchTile,held:1.5))
    for _ in 0..<Disaster.recovery { game.step() }
    while game.encounter(.star) == nil && game.day < 390 { game.step() }
    guard let decoded = game.encounter(.star), let signal = game.journal.last(where:{ $0.kind == .signal }) else {
        throw CheckFailure(text:"lost the old voice")
    }
    try check(decoded.cause == signal.id && decoded.epoch == 2 && game.economy.known.contains(.astronomy) &&
              decoded.text == Meeting.star.text && game.recalling(decoded).satellites.contains(1),
              "electricity receives a signal, astronomy reads it later")
    for i in 0..<565 { game.perform(Cast(.wind,tile:i%24)) }
    try check(Meeting.allCases.allSatisfy { game.encounter($0) != nil } && game.isConsistent,
              "journal pruning should keep the four latest meetings")
    var frames = 0
    var art = Strip()
    for pair in Meeting.allCases {
        for era in Era.allCases where era >= pair.era {
            let scene = World.showcase(era,population:48)
            for span in [320,683,1440,2880,5120] {
                let view = Viewport(artWidth:span,sky:14)
                var shots = Set<[Ink]>()
                for t in [0.2,1.7,3.6,5.43,6.8,8.2,9.83] {
                    let moment = MeetingFrame(pair,age:t)
                    var input = SceneInput(time:3.1,light:Light(hour:pair.hour-12+World.center(pair.tile)*24))
                    input.weather = pair.weather
                    input.closeUp = true
                    input.showSun = false
                    input.showMoon = false
                    input.vehicle = 0.65
                    input.meeting = moment
                    let layout = StreetLayout(scene,width:span,meeting:moment)
                    guard let id = moment.actor(in:scene) else { throw SaveFailure.invalid }
                    let center = Double(layout.people[id])/Double(span)
                    try check(layout.actor == id && layout.nearest(to:center) == id,"could not follow the protagonist")
                    input.street = layout
                    let full = art.paint(scene,in:view,input:input)
                    let camera = LensProjection(width:span,points:615,center:center,zoom:3)
                    let cropped = art.paintLens(scene,in:view,input:input,camera:camera)
                    try check(full.slice(camera.columns).pixels == cropped.pixels &&
                              full.pixels.prefix(14*span).allSatisfy { $0 == 0 },"meeting clip, camera or roof")
                    shots.insert(cropped.pixels)
                    frames += 1
                }
                try check(shots.count >= 5,"motion missing from \(pair) at \(span)")
            }
        }
    }
    print("PASS  4 meetings, source events, orbital decoding, restoration, guided views and \(frames) clipped scenes")
}
