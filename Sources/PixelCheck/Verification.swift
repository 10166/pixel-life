import Foundation
import WorldCore
import PixelArt

struct CheckFailure: LocalizedError {
    let text: String
    var errorDescription: String? { text }
}

func check(_ condition: @autoclosure () throws -> Bool, _ detail: String,
           file: StaticString = #fileID, line: Int = #line) throws {
    if try !condition() { throw CheckFailure(text:"\(file):\(line) — \(detail)") }
}

func testTime() throws {
    for h in [-48,0,2.4,6,12,18,23.999,24,36] {
        let l = Light(hour:Double(h))
        try check(l.local(at:0) == l.local(at:1) || abs(l.local(at:0)-l.local(at:1)) < 0.00001,
                  "the meridian must meet at both ends")
        try check(abs(abs(l.sun-l.moon)-0.5)<0.0001,"celestial separation")
        try check(l.daylight(at:l.sun) > 0.99 && l.daylight(at:l.moon)<0.01,"local noon and midnight")
    }
    try check(Light(hour:6).daylight(at:0.25) > Light(hour:6).daylight(at:0.75),"sunrise direction")
    try check(Light(hour:18).daylight(at:0.25) < Light(hour:18).daylight(at:0.75),"sunset direction")
    try check(Timetable.solar(hour:5,sunrise:5,sunset:20) == 6,"city sunrise")
    try check(Timetable.solar(hour:20,sunrise:5,sunset:20) == 18,"city sunset")
    try check(Timetable.solar(hour:1,sunrise:20,sunset:2) == nil,"no invalid sunrise table")
    var t = Timetable(hour:23)
    t.advance(40,clock:.accelerated)
    try check(abs(t.animatedHour-1)<0.001,"midnight wrap")
    var a = World(seed:55), b = a
    var driver = Driver()
    for _ in 0..<100 {
        _ = driver.advance(&a,elapsed:0.1,pace:.four)
        t.advance(7,clock:.demo)
    }
    for _ in 0..<200 { b.step() }
    try check(a == b, "clock changes must not affect simulation")
    var testTour = World(seed:1206)
    var demo = Driver()
    var changes = [Era]()
    var elapsed = 0.0
    while elapsed < 680 && !testTour.hasLaunched {
        elapsed += 0.1
        demo.advance(&testTour,elapsed:0.1,pace:.tour)
        if let old = demo.outgoing { changes.append(old.era) }
    }
    try check(changes == Array(Era.allCases.dropLast()) && testTour.hasLaunched && elapsed < 620,"all five real-time handovers")
    try check(Pace.tour.multiplier(testTour) == 1, "tour slows to normal after launch")
    testTour.perform(Cast(.meteor,tile:14,held:1.5))
    for _ in 0..<121 { demo.advance(&testTour,elapsed:0.1,pace:.tour) }
    try check(testTour.epoch == 2 && testTour.disaster == nil && demo.outgoing == nil, "fast recovery without manual pace change")
    print("PASS  clocks, local light, seam and fixed-step determinism")
}

func testRoutes() throws {
    var a = World(seed:1206), b = a
    try check(a.food == 18 && a.people.count == 6 && a.flock.count == 2 && a.tiles.count == 24,"opening")
    let before = a
    a.perform(Cast(.rain,tile:8))
    b.perform(Cast(.rain,tile:2))
    for _ in 0..<1800 { a.step(); b.step() }
    try check(a.route == .fields && b.route == .pasture,"player rain changes settlement")
    try check(a.era == .village && b.era == .village,"both subsistence routes advance")
    try check(a.food > 0 && b.food > 0 && a.people[0].distance > 0,"real work and movement")
    try check(a.journal.contains { $0.kind == .route && $0.cause != nil },"cause recorded")
    var wet = before
    wet.perform(Cast(.bolt,tile:10))
    try check(wet.tiles[10].fire > 0 && wet.tiles[11].fire == 0,"single lightning strike")
    wet.perform(Cast(.rain,tile:10))
    try check(wet.tiles[10].fire == 0,"rain extinguishes fire")
    wet.perform(Cast(.shield,tile:9))
    wet.perform(Cast(.bolt,tile:9))
    try check(wet.tiles[9].fire == 0,"shelter")
    for _ in 0..<3 { wet.perform(Cast(.bolt,tile:12)) }
    try check(wet.tiles[12].memory == "雷丘", "third miracle names a place")
    try check(!wet.economy.protected,"no free technology")
    for _ in 0..<(450*15) { wet.step(override:.storm) }
    try check(wet.economy.protected && wet.people.count >= 6, "research responds to storms")
    var wind = before
    wind.perform(Cast(.wind,tile:3))
    try check(wind.alternateBell,"alternate story")
    for _ in 0..<5200 { wind.step() }
    try check(wind.journal.contains { $0.story == 0 && $0.era == .village && $0.text.contains("磨坊") },"wind branch reaches mill")
    var repeated = World(seed:677)
    for n in 0..<9000 {
        if n%43 == 0 { repeated.perform(Cast(.bolt,tile:14)) }
        repeated.step(override:.storm)
    }
    try check(repeated.epoch == 1 && repeated.disaster == nil && repeated.isConsistent,"ordinary hazards never end a world")
    for forecast in Weather.allCases {
        var town = World(seed:7)
        for _ in 0..<4 { town.perform(Cast(.rain,tile:8)) }
        while !town.hasLaunched && town.day < 620 { town.step(override:forecast) }
        try check(town.hasLaunched && town.route == .fields && town.epoch == 1,
                  "unchanging city weather cannot lock the food chain: \(forecast)")
    }
    print("PASS  persistent rain, snow, storms, wind, fog and sun all reach orbit")
    print("PASS  rain branches, movement, emergency jobs, lightning memory, shelter, storm stress")
}

func testProgress() throws {
    var w = World(seed:2026)
    var eras = [Era.camp]
    var previous = w.era
    for _ in 0..<(450*500) {
        w.step(allowLaunch:false)
        if previous != w.era {
            previous = w.era
            eras.append(previous)
            try check(w.food > 0 && w.isConsistent, "live state at transition")
        }
        if w.launchReady { break }
    }
    try check(eras == Era.allCases && w.launchReady,"every age reached")
    try check(w.economy.cityState && w.people.count == 48 && !w.hasLaunched,"city-state, capacity and launch gate")
    let waitTick = w.tick
    try check(w.offline(seconds:999_999) == 0 && w.tick == waitTick,"offline waits for launch")
    w.step()
    w.launch()
    try check(w.hasLaunched && w.satellites == [1],"single launch")
    try check(w.journal.filter { $0.story == 0 }.map(\.era) == Era.allCases,"six bell chapters")
    try check(w.journal.contains { $0.story == 0 && $0.text.contains("报站") },"station chime")
    let final = w
    let old = w.journal.first { $0.story == 0 && $0.era == .kingdom }!
    var memory = w.recalling(old)
    try check(memory.era == .kingdom && !memory.hasLaunched,"kingdom memory")
    memory.perform(Cast(.meteor,tile:12,held:2))
    for _ in 0..<620 { memory.step() }
    try check(w == final,"memory has no side effects")
    try check(Score.chime(.kingdom) != Score.chime(.electric) &&
              Score.chime(.electric) != Score.chime(.orbital),"era timbres")
    try check(Score.chime(.camp).starts(with:Data("RIFF".utf8)) && Score.motif.count == 2,"bell PCM")
    try check(Legend.book.count == 12 && Legend.book.allSatisfy { $0.chapters.count == 6 && !$0.legacy.isEmpty },"72 chapters and legacies")
    print("PASS  technology chain, workforce, 6 bell chapters, satellite, isolated memories, 72 story texts")
}

func testRebirth() throws {
    var w = World.showcase(.orbital,seed:89)
    for _ in 0..<30_000 { w.step() }
    try check(w.hasLaunched,"orbital fixture")
    let meteor = Cast(.meteor,tile:14,held:1.499)
    w.perform(meteor)
    try check(w.disaster == nil && w.tiles[14].crater > 0 && w.hasLaunched,"early release makes a crater")
    for _ in 0..<3 { w.perform(Cast(.rain,tile:2)) }
    let rain = w.tiles[2].memory
    w.perform(Cast(.meteor,tile:14,held:1.5))
    let ground = w.tiles.map(\.ground)
    try check(w.disaster != nil && w.satellites == [1] && w.people.isEmpty && w.tiles.allSatisfy({$0.site == nil}),"ruins and preserved satellite")
    try check(w.disaster?.epicenter == 14,"impact coordinates persisted")
    var accelerated = w
    accelerated.perform(Cast(.rain,tile:12))
    for _ in 0..<540 { accelerated.step() }
    try check(accelerated.epoch == 2,"rain shortens regrowth")
    for _ in 0..<599 { w.step() }
    try check(w.people.isEmpty && !w.flock.isEmpty && w.tiles[10].vegetation > 0,"life returns in order")
    w.step()
    try check(w.epoch == 2 && (4...8).contains(w.people.count) && w.satellites == [1] &&
              w.tiles.map(\.ground) == ground && w.tiles[2].memory == rain && w.era == .camp && !w.hasLaunched,
              "recovery state")
    try check(w.journal.last?.title.contains("不落星") == true && w.relic?.era == .orbital,"old satellite and one relic")
    try check(w.people.contains { $0.child && $0.job == .observe && !$0.walking },
              "the new camp must have a child pointing to the first satellite")
    try check(w.weatherUntilDay == 2, "the weather clock leaked between epochs")
    for cycle in 1...8 {
        w.perform(Cast(.meteor,tile:cycle,held:2))
        for _ in 0...610 { w.step() }
        try check(w.people.contains { $0.child && $0.job == .observe }, "small camps also remember the star")
        try check(w.epoch == cycle+2 && w.isConsistent && w.satellites == [1],"repeat recovery \(cycle)")
    }
    for _ in 0..<(450*450) where !w.hasLaunched { w.step() }
    try check(w.hasLaunched && w.satellites == [1,10] && w.journal.contains { $0.kind == .signal }, "rebuild and decode the prior satellite")
    print("PASS  1.5 s threshold, regrowth, repeated extinction, 不落星, a second satellite")
}

func testSaves() throws {
    let folder = URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
        .appendingPathComponent(".build/Checks/"+UUID().uuidString)
    let store = SaveStore(folder:folder)
    defer { try? FileManager.default.removeItem(at:folder) }
    var a = World(seed:UInt64.max)
    for n in 0..<24_000 {
        if n == 900 { a.perform(Cast(.rain,tile:4)) }
        a.step()
    }
    let first = GameFile(world:a)
    try store.write(first)
    try store.write(first,as:.beforeImpact)
    var file = try store.read(.current)
    try check(file == first,"v1 snapshot round trip")
    for _ in 0..<9600 { a.step(); file.world.step() }
    try check(file.world == a,"RNG, entity ids and work restored")
    try store.write(file)
    try check(try store.read(.backup) == first,"backup rotation")
    try Data([0,3,5,2]).write(to:store.url(.current))
    try check(try store.restore() == first,"corrupt main falls back")
    try store.write(file)
    try check(try store.restore() == file && store.read(.backup) == first,"recover and preserve backup")
    try check(try store.read(.beforeImpact) == first,"independent disaster slot")
    var pending = file
    pending.pendingImpact = Cast(.meteor,tile:3,held:2)
    pending.preferences.offline = false
    _ = pending.resume(at:file.savedAt)
    let key = pending.world.nextID
    _ = pending.resume(at:file.savedAt)
    try check(pending.world.disaster != nil && pending.world.nextID == key,"impact commits exactly once")
    var idle = GameFile(world:World(seed:90))
    idle.preferences.offline = true
    let dt = idle.savedAt.addingTimeInterval(10_000)
    try check(idle.resume(at:dt) == 36_000 && idle.resume(at:dt.addingTimeInterval(-800)) == 0 &&
              idle.resume(at:dt) == 0,"offline cap and clock rollback")
    let failedStore = SaveStore(folder:store.url(.current))
    var writeFailed = false
    do { try failedStore.write(first) } catch { writeFailed = true }
    try check(writeFailed && (try store.restore()) == file,"write failure keeps good file")
    print("PASS  save / restore, atomic rotation, corruption, write failure, pending impact, offline cap")
}

func testGestures() throws {
    let circle = (0...40).map { i in TracePoint(30*cos(Double(i) * .pi/20),30*sin(Double(i) * .pi/20)) }
    let zig = [TracePoint(6,0),TracePoint(35,25),TracePoint(13,28),TracePoint(41,70)]
    let arc = [TracePoint(0,0),TracePoint(24,28),TracePoint(50,0)]
    try check(Gesture.resample(arc).count == 32, "equidistant trace")
    try check(Gesture.interpret(circle) == .rain && Gesture.interpret(zig) == .bolt && Gesture.interpret(arc) == .shield,"recognition")
    try check(Gesture.interpret([TracePoint(0,0),TracePoint(1,1)]) == nil,"ignore ambiguous gesture")
    try check(!Cast(.bolt,tile:3,held:3).fatal,"no other long press is fatal")
    print("PASS  gesture resampling, rain, bolt, protection, low-confidence and destructive-input guards")
}

func verify() throws {
    try testTime()
    try testRoutes()
    try testProgress()
    try testRebirth()
    try testSaves()
    try verifyDamage()
    try testBays()
    try testGestures()
    try verifyArt()
    try checkRiverBanks()
    try verifyAshes()
    try verifyStreetLayout()
    try testIllustrations()
    try testVisualMiracles()
    try testCustoms()
    try testFamilies()
    try testWorkshop()
    try testCollection()
    try testPasture()
    try testContour()
    try testTourCamera()
    try testOpticalCut()
    try testFairs()
    try testBirdFlights()
    try testTownComparison()
    try testSurfaceStride()
    try testMarkets()
    try testStreetMusic()
    try testValleySong()
    try testFacades()
    try testMeetings()
    try testRiverStories()
}
