import Foundation

/// Called only with isolated native diagnostic folders. Reproduce each run
/// from its launch arguments. No frame timing, mutable RNG or saved resident
/// is copied into the control world. The manual impact time is the sole input.
private struct Difference: Error, CustomStringConvertible {
    let description: String
    init(_ name: String, _ reason: String) { description = "\(name) · \(reason)" }
}

private func replay(_ folder: URL) throws -> String {
    let name = folder.deletingLastPathComponent().lastPathComponent
    let flags = try String(contentsOf:folder.appendingPathComponent("options.txt"),encoding:.utf8)
        .split(separator:"\n").map(String.init)
    func value(_ flag: String) -> String? {
        guard let i = flags.firstIndex(of:flag), i+1 < flags.count else { return nil }
        return flags[i+1]
    }
    guard flags.contains("--soak"), flags.contains("--fresh"), flags.contains("--probe"),
          let seed = value("--seed").flatMap(UInt64.init) else { throw Difference(name,"not an isolated clock run") }
    let store = SaveStore(folder:folder.appendingPathComponent("files"))
    let live = try store.read(.current).world
    let storms = flags.contains("--storms")
    let rate: CrisisRate = storms ? .frequent : .peaceful
    let fixture = value("--fixture").flatMap(Int.init).flatMap { Era(rawValue:$0-1) }
    let population = value("--population").flatMap(Int.init)
    var expected = fixture.map { World.showcase($0,seed:seed,population:population) } ?? World(seed:seed)
    if flags.contains("--radio") {
        expected = World.nightPreview(seed:seed)
        guard let scene = live.listening, scene.elapsed <= 1_000_000,
              expected.listening?.origin == scene.origin else { throw Difference(name,"no matching outage") }
        for _ in 0..<scene.elapsed { expected.step(crises:rate) }
        guard live == expected else { throw Difference(name,"rescue or primary world diverged") }
        return "PASS \(name) · seed \(seed) · \(scene.elapsed) search ticks · \(scene.atHome) people · \(scene.phase.rawValue)"
    }
    var events: [String] = []
    func reach(_ stop: Int) throws {
        guard expected.tick <= stop && stop <= live.tick else { throw Difference(name,"invalid step \(stop)") }
        while expected.tick<stop {
            expected.step(crises:rate)
            if let trace = expected.crisisTrace, trace.tick == expected.tick {
                let a = "[crisis] tick=\(trace.tick) epoch=\(expected.epoch) area=\(expected.homeland.rawValue)"
                let b = "cause=\(trace.kind.rawValue) outcome=\(trace.consequence.rawValue)"
                let c = "before=\(trace.prior.rawValue+1) after=\(expected.era.rawValue+1) checkpoint=true"
                events.append([a,b,c].joined(separator:" "))
            }
        }
    }
    if storms && store.exists(.beforeCrisis) {
        let before = try store.read(.beforeCrisis).world
        try reach(before.tick)
        guard before.expectsCrisis, before == expected else { throw Difference(name,"calamity snapshot") }
    }
    if flags.contains("--journey"), let change = live.journal.first(where:{ $0.kind == .extinction }) {
        let before = try store.read(.beforeImpact).world
        try reach(before.tick)
        guard expected == before else { throw Difference(name,"impact snapshot") }
        try reach(change.tick)
        expected.perform(Cast(.meteor,tile:14,held:1.6))
    }
    try reach(live.tick)
    if storms {
        let journal = try String(contentsOf:folder.appendingPathComponent("runtime.log"),encoding:.utf8)
        let recorded = journal.components(separatedBy:"\n").filter { $0.hasPrefix("[crisis]") }
        guard events == recorded else { throw Difference(name,"event sequence") }
    }
    guard live == expected else {
        throw Difference(name,"\(live.tick) steps · dice=\(live.dice==expected.dice) people=\(live.people==expected.people) history=\(live.journal==expected.journal) memories=\(live.memories==expected.memories)")
    }
    return "PASS \(name) · seed \(seed) · \(live.tick) steps · epoch \(live.epoch) · day \(live.day) · \(events.count) events"
}

@main enum ReplayChecks {
    static func main() async {
        do {
            let results = try await withThrowingTaskGroup(of:String.self,returning:[String].self) { group in
                for path in CommandLine.arguments.dropFirst() {
                    group.addTask { try replay(URL(fileURLWithPath:path,isDirectory:true)) }
                }
                var rows = [String]()
                for try await row in group { rows.append(row) }
                return rows.sorted()
            }
            guard !results.isEmpty else { throw Difference("replay","no native runs") }
            for row in results { print(row) }
        } catch {
            print("FAIL",error)
            exit(1)
        }
    }
}
