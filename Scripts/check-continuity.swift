import Foundation

// Pair a river that answers its radio with an untouched copy. The call is
// interrupted halfway through tuning. Before reconnecting, let the original
// town reach another epoch and wait at least 120 game days in all.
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
    // IDs of later journal entries can shift after adding rescue scenes.
    if a.dog != b.dog {
        guard var dog = a.dog, let original = b.dog, let key = dog.firstReturn,
              let oldKey = original.firstReturn, key >= oldKey, key-oldKey <= 5 else { return "dog history" }
        dog.firstReturn = oldKey
        if dog != original { return "dog position" }
    }
    return nil
}

private struct Checkpoint: Sendable {
    let day: Int
    let epoch: Int
    let rescue: LastLight
    var meteor = false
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

    mutating func interrupt(_ w: inout World, day: Int, seed: Int) throws -> Checkpoint {
        let first = Refuge.allCases[seed % 3]
        let mark = w.tick
        calls[w.lastLight?.cause?.rawValue ?? "主动",default:0] += 1
        guard w.radio(.connect), w.radio(.answer), w.radio(.depart(first)) else {
            throw Difference(seed:seed,tick:mark,detail:"answer")
        }
        for _ in 0..<500 where w.listening?.phase != .searching { w.step() }
        guard let s = w.listening, s.phase == .searching, w.radio(.tune(s.frequency)) else {
            throw Difference(seed:seed,tick:mark,detail:"tune")
        }
        w.step()
        w.step()
        guard w.listening?.tuned == 2, w.radio(.pause), w.radio(.disconnect), mark == w.tick,
              let rescue = w.lastLight else { throw Difference(seed:seed,tick:mark,detail:"partial signal") }
        try reload(&w,seed)
        return Checkpoint(day:day,epoch:w.epoch,rescue:rescue)
    }

    mutating func resume(_ w: inout World, from call: Checkpoint, ending: SafeHaven, seed: Int) throws {
        if !call.meteor { natural += 1 }
        if w.homeland != call.rescue.region { crossed += 1 }
        try reload(&w,seed)
        guard w.radio(.connect), w.radio(.pause), let station = call.rescue.target else {
            throw Difference(seed:seed,tick:w.tick,detail:"reconnect")
        }
        w.step()
        w.step()
        guard w.listening?.phase == .escort, w.listening?.heard == [station] else {
            throw Difference(seed:seed,tick:w.tick,detail:"lost signal")
        }
        for _ in 0..<2_500 where w.listening?.phase != .decision { w.step() }
        guard w.listening?.atHome == 8, w.radio(.finish(ending)), w.radio(.disconnect),
              w.lastLight?.region == call.rescue.region, w.lastLight?.ending == ending else {
            throw Difference(seed:seed,tick:w.tick,detail:"arrival")
        }
    }

    mutating func check(_ seed: Int) throws {
        let rate: CrisisRate = seed.isMultiple(of:3) ? .frequent : .usual
        var a = World(seed:UInt64(seed)), b = a
        let ending: SafeHaven = seed.isMultiple(of:2) ? .lights : .passage
        var checkpoint: Checkpoint?
        for day in 1...1_200 {
            for _ in 0..<World.ticksPerDay {
                a.step(crises:rate)
                b.step(crises:rate)
                if let event = a.crisisTrace, event.tick == a.tick {
                    events += 1
                    if b.crisisTrace != event { throw Difference(seed:seed,tick:a.tick,detail:"event") }
                    if event.consequence == .extinction { extinctions += 1 }
                    if checkpoint != nil && (event.consequence == .collapse || event.consequence == .retreat) {
                        retreats += 1
                    }
                }
            }
            if let detail = compare(a,b) { throw Difference(seed:seed,tick:a.tick,detail:detail) }
            if day.isMultiple(of:125) && (!a.isConsistent || !b.isConsistent) {
                throw Difference(seed:seed,tick:a.tick,detail:"invalid world")
            }
            // If no one called by day 635, use the manual receiver. Waiting
            // for safety still takes priority over the fallback date.
            if a.lastLight?.ending == nil && checkpoint == nil && (a.incomingCall || day >= 635) && a.canListen {
                checkpoint = try interrupt(&a,day:day,seed:seed)
            }
            guard let saved = checkpoint else { continue }
            guard a.lastLight == saved.rescue else { throw Difference(seed:seed,tick:a.tick,detail:"background progress") }
            if day >= saved.day+90 && a.epoch == saved.epoch && !saved.meteor && a.canListen {
                let stone = Cast(.meteor,tile:13,held:2)
                a.perform(stone)
                b.perform(stone)
                guard a.disaster != nil && !a.radio(.connect) else {
                    throw Difference(seed:seed,tick:a.tick,detail:"answered during regrowth")
                }
                checkpoint?.meteor = true
            }
            if a.epoch > saved.epoch && a.canListen && day >= saved.day+120 {
                try resume(&a,from:saved,ending:ending,seed:seed)
                checkpoint = nil
            }
        }
        guard a.lastLight?.ending == ending else { throw Difference(seed:seed,tick:a.tick,detail:"missing chapter") }
        if a.journal.count == 512 { saturated += 1 }
        try reload(&a,seed)
        for item in a.journal where item.radio != nil {
            if a.recalling(item).listening != item.radio {
                throw Difference(seed:seed,tick:a.tick,detail:"flashback")
            }
            flashbacks += 1
        }
        // Even with the oldest memories retired, the other ending must work.
        for _ in 0..<1_600 where !a.canListen {
            a.step(crises:rate)
            b.step(crises:rate)
        }
        guard a.radio(.connect), a.radio(.restart) else { throw Difference(seed:seed,tick:a.tick,detail:"retry") }
        for _ in 0..<2_500 where a.listening?.phase != .decision { a.step() }
        let other: SafeHaven = ending == .lights ? .passage : .lights
        guard a.listening?.atHome == 8, a.radio(.finish(other)), a.radio(.disconnect),
              a.lastLight?.ending == other, compare(a,b) == nil, a.isConsistent else {
            throw Difference(seed:seed,tick:a.tick,detail:"second ending")
        }
        try reload(&a,seed)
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
            print("events=\(full.events) extinctions=\(full.extinctions) retreatsWhileAway=\(full.retreats) natural=\(full.natural)")
            print("changedRegion=\(full.crossed) fullJournals=\(full.saturated) flashbacks=\(full.flashbacks) reloads=\(full.reloads)")
        } catch { print("FAIL",error); exit(1) }
    }
}
