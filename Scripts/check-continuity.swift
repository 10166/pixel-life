import Foundation

// Two copies of one settlement suffer the same power failure. One is
// suspended and reloaded mid-tuning, the other runs without interruption.
// Then let both play on through later crises, extinctions and new eras.
private struct Difference: Error, CustomStringConvertible {
    let seed: Int
    let tick: Int
    let detail: String
    var description: String { "seed \(seed) · tick \(tick) · \(detail)" }
}

private func compare(_ a: World, _ b: World) -> String? {
    if a.tick != b.tick || a.epoch != b.epoch || a.dawn != b.dawn || a.era != b.era ||
       a.homeland != b.homeland { return "generation" }
    if a.dice != b.dice || a.crisis?.dice != b.crisis?.dice { return "random stream" }
    if a.people != b.people || a.flock != b.flock { return "people and sheep" }
    if a.food != b.food || a.route != b.route || a.economy != b.economy { return "economy" }
    if a.tiles != b.tiles || a.weather != b.weather || a.prediction != b.prediction { return "terrain or weather" }
    if a.threat != b.threat || a.warningTicks != b.warningTicks || a.crisisTrace != b.crisisTrace { return "danger" }
    if a.disaster?.age != b.disaster?.age || a.disaster?.ruins != b.disaster?.ruins ||
       a.disaster?.epicenter != b.disaster?.epicenter || a.disaster?.calamity != b.disaster?.calamity { return "ruins" }
    if a.hasLaunched != b.hasLaunched || a.satellites != b.satellites || a.relic != b.relic { return "inheritance" }
    if a.dog != b.dog { return "dog" }
    if a.lastLight != b.lastLight { return "rescue" }
    if a.nextID != b.nextID { return "history" }
    return nil
}

private struct Visits: Sendable {
    var calls = [String:Int]()
    var events = 0, extinctions = 0, natural = 0, retreats = 0
    var journeys = 0, crossed = 0, saturated = 0, flashbacks = 0, reloads = 0

    mutating func reload(_ world: inout World, _ seed: Int) throws {
        let file = GameFile(world:world)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let restored = try SaveStore.decode(encoder.encode(file))
        guard file == restored else { throw Difference(seed:seed,tick:world.tick,detail:"save mismatch") }
        world = restored.world
        reloads += 1
    }

    mutating func check(_ seed: Int) throws {
        let rate: CrisisRate = seed.isMultiple(of:3) ? .frequent : .usual
        var a = World.showcase(seed%2 == 0 ? .electric : .orbital,seed:UInt64(seed),population:8+seed%41)
        let original = a.homeland
        var b = a
        let ending: SafeHaven = seed.isMultiple(of:5) || seed%5 == 1 ? .lights : .passage
        let first = Refuge.allCases[seed % 3]
        func problem(_ detail: String) -> Difference { Difference(seed:seed,tick:a.tick,detail:detail) }
        func both(_ action: RadioOrder) -> Bool { a.radio(action) && b.radio(action) }
        func cast(_ action: Cast) { a.perform(action); b.perform(action) }
        func pair() { a.step(crises:rate); b.step(crises:rate) }
        func checkPair() throws {
            guard a.isConsistent, a == b else { throw problem(compare(a,b) ?? "save or journal") }
        }
        // Every pair gets one induced failure. Subsequent disruptions are
        // entirely driven by the independent, seeded disaster clock.
        cast(Cast(.rain,tile:World.stationTile))
        cast(Cast(.bolt,tile:World.stationTile))
        guard a.nightWarning, !a.radio(.answer) else { throw problem("warning") }
        for _ in 0..<124 { pair() }
        guard a.expectsCrisis else { throw problem("missed boundary") }
        try reload(&a,seed)
        var saved = a
        saved.perform(Cast(.shield,tile:World.stationTile))
        saved.step(crises:rate)
        guard saved.listening == nil, saved.crisisTrace?.consequence == .saved else { throw problem("protection") }
        pair()
        let born = a.tick
        let neighbors = a.people
        guard let origin = a.listening?.origin, origin.crew.map({a.people[$0].name}) == origin.names,
              origin.tick == born, a.tick == 125, both(.answer), both(.depart(first)) else { throw problem("answer") }
        for _ in 0..<300 where a.listening?.phase != .searching { pair() }
        guard let s = a.listening, s.phase == .searching, both(.tune(s.frequency)) else { throw problem("tune") }
        pair()
        pair()
        guard a.listening?.tuned == 2, a.radio(.pause) else { throw problem("partial signal") }
        try reload(&a,seed)
        for _ in 0..<120 { a.step(crises:rate) }
        guard a.offline(seconds:14400) == 0, a.radio(.pause) else { throw problem("pause") }
        try checkPair()
        pair()
        pair()
        guard a.listening?.phase == .escort, a.listening?.heard == [first] else { throw problem("lost signal") }
        for _ in 0..<2_500 where a.listening?.phase != .decision { pair() }
        guard let done = a.listening, done.atHome == 8, done.elapsed == a.tick-born, a.people == neighbors,
              done.heard == [first] else { throw problem("arrival") }
        try checkPair()
        var fork = a
        let other: SafeHaven = ending == .lights ? .passage : .lights
        guard both(.finish(ending)), fork.radio(.finish(other)),
              both(.rebuild), fork.radio(.rebuild) else { throw problem("choice") }
        try reload(&a,seed)
        for _ in 0..<LastLight.restoreTicks {
            pair()
            fork.step(crises:rate)
        }
        guard a.nightMemory?.ending == ending, fork.nightMemory?.ending == other, fork.isConsistent,
              fork.people == a.people, fork.era == a.era, fork.tick == a.tick,
              abs(a.food-fork.food) == neighbors.count+2,
              abs(a.tiles[World.stationTile].shield-fork.tiles[World.stationTile].shield) == World.ticksPerDay
        else { throw problem("rebuild") }
        try checkPair()
        var regionChanged = false
        for day in 1...1_200 {
            for _ in 0..<World.ticksPerDay {
                pair()
                if let event = a.crisisTrace, event.tick == a.tick {
                    events += 1
                    if b.crisisTrace != event { throw problem("event") }
                    if event.consequence == .extinction { extinctions += 1 }
                    if event.consequence == .collapse || event.consequence == .retreat { retreats += 1 }
                    if let scene = a.listening {
                        guard scene.origin?.tick == a.tick, scene.origin?.epoch == a.epoch,
                              scene.cause == event.kind, scene.origin?.prior == event.prior else { throw problem("disconnected") }
                        calls[event.kind.rawValue,default:0] += 1
                        natural += 1
                    }
                }
            }
            if a.homeland != original { regionChanged = true }
            if let detail = compare(a,b) { throw problem(detail) }
            if day == 120 && seed%4 == 0 && a.threat == nil && a.disaster == nil && a.listening == nil {
                cast(Cast(.meteor,tile:13,held:2))
                guard a.disaster != nil && !a.radio(.answer) else { throw problem("regrowth") }
            }
        }
        if regionChanged { crossed += 1 }
        if a.journal.count == 512 { saturated += 1 }
        try reload(&a,seed)
        for item in a.journal where item.radio != nil {
            if a.recalling(item).listening != item.radio { throw problem("flashback") }
            flashbacks += 1
        }
        try checkPair()
        journeys += 1
    }

    mutating func append(_ r: Visits) {
        calls.merge(r.calls,uniquingKeysWith:+)
        events += r.events
        extinctions += r.extinctions
        retreats += r.retreats
        natural += r.natural
        journeys += r.journeys
        crossed += r.crossed
        saturated += r.saturated
        flashbacks += r.flashbacks
        reloads += r.reloads
    }
}

@main enum Continuity {
    static func main() async {
        let args = CommandLine.arguments
        guard args.count == 4, let count = Int(args[1]), count > 0,
              let start = Int(args[2]), start >= 0, start <= Int.max-count,
              let jobs = Int(args[3]), jobs >= 0 else {
            print("Use make continuity COUNT=1024 START=50000 JOBS=8")
            exit(64)
        }
        let cores = ProcessInfo.processInfo.activeProcessorCount
        let workers = min(count,cores,jobs == 0 ? max(1,cores-1) : jobs)
        let began = ContinuousClock.now
        do {
            let full = try await withThrowingTaskGroup(of:Visits.self) { group in
                for i in 0..<workers {
                    group.addTask {
                        var part = Visits()
                        for seed in stride(from:start+i,to:start+count,by:workers) {
                            try Task.checkCancellation()
                            try part.check(seed)
                        }
                        return part
                    }
                }
                var combined = Visits()
                for try await part in group { combined.append(part) }
                return combined
            }
            print("PASS \(start)...\(start+count-1) · \(full.journeys) pairs × 1200 days · \(workers) workers · \(began.duration(to:.now))")
            print(full.calls.keys.sorted().map { "\($0)=\(full.calls[$0] ?? 0)" }.joined(separator:" "))
            print("events=\(full.events) extinctions=\(full.extinctions) retreats=\(full.retreats) natural=\(full.natural)")
            print("changedRegion=\(full.crossed) fullJournals=\(full.saturated) flashbacks=\(full.flashbacks) reloads=\(full.reloads)")
        } catch { print("FAIL",error); exit(1) }
    }
}
