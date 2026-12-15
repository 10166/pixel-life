import Foundation
import WorldCore

struct Outcome: Sendable {
    var seed: UInt64
    var route: Route
    var stages: [Int]
    var starvation: Int
    var launched: Bool
    var reborn: Bool
    var tourTime: Double
}

func runSeed(_ seed: UInt64) -> Outcome {
    var world = World(seed:seed)
    var stages = [1]
    var prev = world.era
    var elapsed: Double = 0
    var start = 0
    while !world.hasLaunched && world.day < 660 {
        world.step()
        if world.era != prev || world.hasLaunched {
            var fixture = World.showcase(prev, seed: seed)
            fixture.step()
            elapsed += Double(world.tick-start) / (Pace.tour.multiplier(fixture) * 5)
            stages.append(world.day)
            prev = world.era
            start = world.tick
        }
    }
    let route = world.route, short = world.economy.shortDays, complete = world.hasLaunched
    world.perform(Cast(.meteor,tile:14,held:1.5))
    var ticks = 0
    while world.epoch == 1 && ticks <= 750 { world.step(); ticks += 1 }
    let reborn = world.epoch == 2 && world.era == .camp && (4...8).contains(world.people.count)
        && world.satellites == [1] && world.journal.contains { $0.title.contains("不落星") }
    return Outcome(seed:seed, route:route, stages:stages, starvation:short,
                   launched:complete, reborn:reborn, tourTime:elapsed)
}

func sweep(_ samples: Int) async {
    let clock = ContinuousClock()
    let start = clock.now
    let results = await withTaskGroup(of: Outcome.self, returning:[Outcome].self) { group in
        var outcomes = [Outcome]()
        let slots = min(samples,max(1,ProcessInfo.processInfo.activeProcessorCount-1))
        for i in 0..<slots { group.addTask { runSeed(UInt64(i)) } }
        var next = slots
        while let result = await group.next() {
            outcomes.append(result)
            if next < samples {
                let seed = UInt64(next)
                group.addTask { runSeed(seed) }
                next += 1
            }
        }
        return outcomes.sorted { $0.seed < $1.seed }
    }
    for r in results.prefix(5) {
        print("seed \(r.seed) \(r.route.rawValue) days \(r.stages) tour \(String(format:"%.1f",r.tourTime))s")
    }
    let stuck = results.filter { !$0.launched || !$0.reborn || $0.stages.count != 7 }
    let days = results.compactMap { $0.stages.last }.sorted()
    let times = results.map(\.tourTime)
    let farms = results.filter { $0.route == .fields }.count
    let failed = results.filter { $0.starvation > 0 }.count
    print("n=\(samples) fields=\(farms) pasture=\(samples-farms) shortage=\(failed) stuck=\(stuck.count) " +
          "reborn=\(results.filter(\.reborn).count) days=\(days[0])...\(days[samples-1]) median=\(days[samples/2])")
    print("tour=\(times.min()!)...\(times.max()!)s, wall=\(start.duration(to:clock.now))")
    let milestones = Era.allCases.map(\.title) + ["卫星入轨"]
    for (i,name) in milestones.enumerated() {
        let moments = results.compactMap { $0.stages.indices.contains(i) ? $0.stages[i] : nil }.sorted()
        if let first = moments.first, let last = moments.last {
            print("\(name) day median=\(moments[moments.count/2]) range=\(first)...\(last)")
        }
    }
    for r in stuck.prefix(3) { print("FAILED seed",r.seed,r.stages) }
    if !stuck.isEmpty || failed > 0 || (samples >= 100 && (farms == 0 || farms == samples)) { exit(1) }
}
