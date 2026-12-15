import Foundation
import WorldCore

// Fast, deterministic runs of the production driver. Only the clock is virtual.
// Input and save boundaries depend on the seed, never on worker scheduling.
private enum Scenario: Int, CaseIterable {
    case natural, river, pasture, wind, lightning, shelter, pebble, growth
    var name: String { ["自然演进","河湾降雨","牧场降雨","风声传承","引雷研究","庇护旧物","小陨石","焦土复绿"][rawValue] }
}

private enum Checkpoint: Int, CaseIterable {
    case pending, ruins, newDay, signal, orbit
    var name: String { ["撞击前","废墟中","重生后","收到回信","第二次发射"][rawValue] }
}

private struct Fault: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

private struct Row: Sendable, Equatable {
    let seed: UInt64
    let scenario, checkpoint, firstRoute, secondRoute: String
    let firstLaunch, settlers, reception, secondLaunch: Int
    let wind, compared: Bool
    let ticks: Int
    var line: String {
        "\(seed),\(scenario),\(checkpoint),\(firstRoute),\(firstLaunch),\(settlers),\(secondRoute),\(reception),\(secondLaunch),\(wind ? "风声" : "羊铃"),\(ticks),\(compared ? 1 : 0)\n"
    }
}

private struct Trial {
    let seed: UInt64
    let scenario: Scenario
    let point: Checkpoint
    var world: World
    var reference: World?
    var driver = Driver()
    var reloads = 0

    init(seed: UInt64, compare: Bool) {
        self.seed = seed
        let styles = UInt64(Scenario.allCases.count)
        scenario = Scenario.allCases[Int(seed % styles)]
        point = Checkpoint.allCases[Int(seed / styles % UInt64(Checkpoint.allCases.count))]
        world = World(seed:seed)
        if compare { reference = world }
    }

    func require(_ ok: Bool, _ detail: String) throws {
        if !ok {
            throw Fault("seed=\(seed) \(scenario.name) \(point.name) epoch=\(world.epoch) day=\(world.day) tick=\(world.tick) \(detail)")
        }
    }

    mutating func cast(_ action: Cast) {
        world.perform(action)
        reference?.perform(action)
    }

    // 0.3125 s at 96x is exactly 150 steps, with no fractional debt.
    // A matched reference run calls step() directly and is never reloaded.
    mutating func advance(_ batches: Int) throws {
        for _ in 0..<batches {
            let n = driver.advance(&world,elapsed:0.3125,pace:.normal,momentary:.ninetySix)
            try require(n == 150 && driver.pending == 0,"driver lost a tick")
            if reference != nil { for _ in 0..<n { reference?.step() } }
        }
    }

    mutating func checkpoint(_ stage: Checkpoint, pending: Cast? = nil) throws {
        if stage == point {
            let time = Date(timeIntervalSinceReferenceDate:Double(world.tick)/5)
            let file = GameFile(world:world,date:time,pendingImpact:pending)
            let encoder = PropertyListEncoder()
            encoder.outputFormat = .binary
            var copy = try SaveStore.decode(encoder.encode(file))
            try require(copy == file,"binary save differs")
            let advanced = copy.resume(at:time)
            try require(advanced == 0 && copy.pendingImpact == nil,"unexpected progress on resume")
            world = copy.world
            reloads += 1
            if let pending { reference?.perform(pending) }
        } else if let pending {
            cast(pending)
        }
        if let reference { try require(reference == world,"reloaded 96× and direct 1× states differ") }
    }

    mutating func reachOrbit() throws {
        var stages = [world.era]
        var heard = false
        while !world.hasLaunched && world.day < 660 {
            let era = world.era
            try advance(3)
            if era != world.era { stages.append(world.era) }
            if world.epoch == 2 && !heard && world.economy.known.contains(.electricity) {
                try require(world.journal.last(where:{ $0.kind == .signal })?.epoch == 2,"no signal at grid activation")
                try checkpoint(.signal)
                heard = true
            }
        }
        try require(world.hasLaunched && stages == Era.allCases && world.epoch == world.satellites.last,"launch or era missing")
        let age = world.epoch
        let chapters = world.journal.filter { $0.epoch == age && $0.story == 0 }.map(\.era)
        try require(chapters == Era.allCases,"bell chapters out of order")
        try require(world.isConsistent && world.economy.shortDays == 0,"invalid world or food shortage")
        if let reference { try require(reference == world,"different state at launch") }
    }

    mutating func run() throws -> Row {
        switch scenario {
        case .natural, .shelter, .growth: break
        case .river: cast(Cast(.rain,tile:8))
        case .pasture: cast(Cast(.rain,tile:2))
        case .wind: cast(Cast(.wind,tile:3,from:6))
        case .lightning: for _ in 0..<3 { cast(Cast(.bolt,tile:16)) }
        case .pebble:
            cast(Cast(.meteor,tile:10,held:1.49))
            try require(world.disaster == nil && world.tiles[10].crater > 0,"short meteor was not local")
        }
        try reachOrbit()
        try require(world.satellites == [1] && world.firstSignalWind == (scenario == .wind),"wrong first payload")
        if scenario == .lightning { try require(world.economy.protected,"no conductor") }
        let first = world.day, route = world.route
        if scenario == .shelter { cast(Cast(.shield,tile:9)) }
        // Vary when the player releases the meteor relative to the last day.
        let interval = Int((seed / 40) % 3)
        try advance(interval)
        try checkpoint(.pending,pending:Cast(.meteor,tile:Int(seed % 24),held:1.5))
        try require(world.disaster != nil && world.people.isEmpty,"charged meteor lost")
        if scenario == .shelter { try require(world.relic?.tile == 9,"shield lost its relic") }
        try advance(2)
        try checkpoint(.ruins)
        if scenario == .growth {
            cast(Cast(.rain,tile:8))
            cast(Cast(.grow,tile:11))
        }
        try advance(2)
        try checkpoint(.newDay)
        try require(world.epoch == 2 && world.era == .camp && world.satellites == [1] &&
                    (4...8).contains(world.people.count) && world.journal.contains { $0.ceremony == .firstStar },
                    "new world did not inherit the star")
        let settlers = world.people.count
        try reachOrbit()
        try checkpoint(.orbit)
        let launches = world.journal.filter { $0.kind == .launch }
        let signals = world.journal.filter { $0.kind == .signal }
        let meeting = world.encounter(.star)
        let reel = RiverStory(.stars,in:world)
        try require(reloads == 1 && world.satellites == [1,2] && launches.map(\.epoch) == [1,2],"orbit not preserved")
        try require(signals.count == 1 && signals[0].epoch == 2 && signals[0].cause == launches[0].id &&
                    signals[0].changed == (scenario == .wind) && meeting?.cause == signals[0].id &&
                    meeting?.changed == signals[0].changed && reel.pages.last?.id == meeting?.id,
                    "broken reply or replay chain")
        return Row(seed:seed,scenario:scenario.name,checkpoint:point.name,firstRoute:route.rawValue,
                   secondRoute:world.route.rawValue,firstLaunch:first,settlers:settlers,reception:signals[0].day,
                   secondLaunch:world.day,wind:scenario == .wind,compared:reference != nil,ticks:world.tick)
    }
}


private struct Summary: Encodable {
    struct Range: Encodable {
        let minDay, medianDay, maxDay: Int
        init(_ values: [Int]) {
            let sorted = values.sorted()
            minDay = sorted[0]; medianDay = sorted[sorted.count/2]; maxDay = sorted[sorted.count-1]
        }
    }
    let startSeed: UInt64
    let worlds, workers, paired, reloads, ticks, bells, wind: Int
    let elapsedSeconds: Double
    let scenarios, checkpoints, routes, secondRoutes: [String:Int]
    let firstLaunch, signal, secondLaunch: Range
}

@main
private enum EpochCheck {
    static func main() async {
        do { try await run() }
        catch {
            FileHandle.standardError.write(Data("FAIL \(error)\n".utf8))
            exit(1)
        }
    }
    static func run() async throws {
        let args = Array(CommandLine.arguments.dropFirst())
        let capacity = max(1,ProcessInfo.processInfo.activeProcessorCount-1)
        guard args.count == 3, let count = Int(args[0]), (1...1_000_000).contains(count),
              let start = UInt64(args[1]), start <= .max - UInt64(count-1),
              let jobs = Int(args[2]), jobs >= 0 else {
            throw Fault("make epochs COUNT=100 START=0 JOBS=0 · 1…1000000 个种子，JOBS=0 自动选择并发数")
        }
        let workers = min(count,capacity,jobs == 0 ? capacity : jobs)
        let started = ContinuousClock.now
        let rows = try await withThrowingTaskGroup(of:[Row].self) { group in
            for id in 0..<workers {
                group.addTask {
                    var result = [Row]()
                    for i in stride(from:id,to:count,by:workers) {
                        try Task.checkCancellation()
                        let seed = start + UInt64(i)
                        do {
                            // Every combination of input and save phase gets a full
                            // reference run. Spread another 1% across larger batches.
                            var trial = Trial(seed:seed,compare:i < 40 || i % 101 == 0)
                            result.append(try trial.run())
                        } catch { throw Fault("seed=\(seed) \(error)") }
                    }
                    return result
                }
            }
            var results = [Row]()
            for try await batch in group { results.append(contentsOf:batch) }
            return results.sorted { $0.seed < $1.seed }
        }
        let duration = started.duration(to:.now).components
        let seconds = Double(duration.seconds)+Double(duration.attoseconds)*1e-18
        guard rows.count == count, rows.enumerated().allSatisfy({ $0.element.seed == start + UInt64($0.offset) })
            else { throw Fault("seed gap or duplicate") }
        let wind = rows.filter(\.wind).count
        func sizes(_ path: KeyPath<Row,String>) -> [String:Int] {
            Dictionary(grouping:rows,by: { $0[keyPath:path] }).mapValues(\.count)
        }
        let stats = Summary(startSeed:start,worlds:count,workers:workers,paired:rows.filter(\.compared).count,
                            reloads:count,ticks:rows.reduce(0){ $0+$1.ticks },bells:count-wind,wind:wind,
                            elapsedSeconds:seconds,scenarios:sizes(\.scenario),checkpoints:sizes(\.checkpoint),
                            routes:sizes(\.firstRoute),secondRoutes:sizes(\.secondRoute),
                            firstLaunch:.init(rows.map(\.firstLaunch)),signal:.init(rows.map(\.reception)),
                            secondLaunch:.init(rows.map(\.secondLaunch)))
        let folder = URL(fileURLWithPath:"build",isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
        var csv = "seed,scenario,reload,firstRoute,firstLaunch,newcomers,secondRoute,signal,secondLaunch,payload,ticks,paired\n"
        for row in rows { csv.append(row.line) }
        try Data(csv.utf8).write(to:folder.appendingPathComponent("跨纪快验.csv"),options:.atomic)
        try encoder.encode(stats).write(to:folder.appendingPathComponent("跨纪快验.json"),options:.atomic)
        print("PASS seeds \(start)…\(rows[count-1].seed) worlds=\(count) workers=\(workers) ticks=\(stats.ticks) paired=\(stats.paired) reloads=\(count)")
        print("PASS launches=\(count*2) rebirths=\(count) signals=\(count) bell=\(stats.bells) wind=\(wind) time=\(String(format:"%.3f",seconds))s")
    }
}
