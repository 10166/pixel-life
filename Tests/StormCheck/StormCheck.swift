import Foundation
import WorldCore

private struct Verdict: Sendable {
    var seed: UInt64
    var timeline = [CrisisTrace]()
    var regions = [Homeland]()
    var firstOrbit: Int?
    var recovered = 0
    var reborn = 0
    var reloads = 0
    var reorbited = 0
    var problem: String?
}

private func play(_ seed: UInt64) -> Verdict {
    var result = Verdict(seed:seed)
    var world = World(seed:seed)
    var awaiting: Era?
    var oldStyle = world.homeland
    var oldEpoch = 1
    var launched = false
    var lastChecked = 0
    result.regions = [oldStyle]
    for _ in 0..<(600*World.ticksPerDay) {
        // Three out of four runs have no player actions at all.
        if seed%4 == 3, world.warningTicks == 29, let warning = world.threat {
            world.perform(Cast(warning.kind.remedy,tile:warning.tile))
        }
        world.step(crises:.usual)
        if world.warningTicks == 90 && result.reloads == 0 {
            do {
                let file = GameFile(world:world)
                let encoder = PropertyListEncoder()
                encoder.outputFormat = .binary
                let loaded = try SaveStore.decode(encoder.encode(file))
                guard loaded == file else { result.problem = "reload mismatch"; break }
                world = loaded.world
                result.reloads += 1
            } catch { result.problem = "reload failed \(error)"; break }
        }
        if let trace = world.crisisTrace, trace.tick > lastChecked {
            lastChecked = trace.tick
            result.timeline.append(trace)
            if trace.consequence == .retreat || trace.consequence == .collapse {
                let loss = trace.consequence == .retreat ? 1 : 2
                guard trace.prior.rawValue-world.era.rawValue == loss, !world.people.isEmpty,
                      world.homeland == oldStyle, !world.hasLaunched,
                      world.economy.known.allSatisfy({ $0.era < world.era }) else {
                    result.problem = "incomplete setback"; break
                }
                awaiting = max(awaiting ?? .camp,trace.prior)
            } else if trace.consequence == .extinction {
                guard world.disaster != nil && world.people.isEmpty else { result.problem = "missing ruins"; break }
                awaiting = nil
            }
            guard world.isConsistent else { result.problem = "inconsistent at \(trace)"; break }
        }
        if world.epoch != oldEpoch {
            guard world.homeland != oldStyle && world.era == .camp && (4...8).contains(world.people.count)
                    && world.isConsistent else { result.problem = "rebirth mismatch"; break }
            oldStyle = world.homeland
            result.regions.append(oldStyle)
            result.reborn += 1
            oldEpoch = world.epoch
        }
        if let former = awaiting, world.era >= former && world.disaster == nil {
            result.recovered += 1
            awaiting = nil
        }
        if !launched && world.hasLaunched {
            if result.firstOrbit == nil { result.firstOrbit = world.tick/World.ticksPerDay+1 }
            else { result.reorbited += 1 }
        }
        launched = world.hasLaunched
    }
    if !world.isConsistent || Set(world.satellites).count != world.satellites.count {
        result.problem = result.problem ?? "invalid final save"
    }
    return result
}

@main enum StormCheck {
    static func main() async {
        let args = CommandLine.arguments.dropFirst().compactMap(Int.init)
        let count = max(1,args.first ?? 100)
        let start = max(0,args.dropFirst().first ?? 0)
        let jobs = args.dropFirst(2).first ?? 0
        let slots = min(count,jobs>0 ? jobs : max(1,ProcessInfo.processInfo.activeProcessorCount-1))
        guard start<=Int.max-count else { exit(64) }
        if CommandLine.arguments.contains("--radio") {
            do { try await checkRadio(count:count,start:start,workers:slots) }
            catch { print("FAIL",error); exit(1) }
            return
        }
        if CommandLine.arguments.contains("--homelands") {
            do { try await compareHomelands(count:count,start:start,workers:slots) }
            catch { print("FAIL",error); exit(1) }
            return
        }
        if CommandLine.arguments.contains("--rehearse") {
            await stormRehearsal(count:count,start:start,workers:slots)
            return
        }
        let time = ContinuousClock.now
        let results = await withTaskGroup(of:[Verdict].self,returning:[Verdict].self) { group in
            for i in 0..<slots { group.addTask {
                stride(from:start+i,to:start+count,by:slots).map { play(UInt64($0)) }
            } }
            var all = [Verdict]()
            for await trial in group { all += trial }
            return all.sorted { $0.seed < $1.seed }
        }
        let failed = results.filter { $0.problem != nil || $0.reloads != 1 }
        for v in failed.prefix(5) { print("FAIL",v.seed,v.problem ?? "no reload") }
        guard failed.isEmpty else { exit(1) }
        let events = results.flatMap(\.timeline)
        let regions = Set(results.flatMap(\.regions))
        let blind = results.filter { $0.seed%4 != 3 }
        let first = blind.compactMap(\.firstOrbit).sorted()
        let sheltered = results.filter { $0.seed%4 == 3 }
        guard sheltered.allSatisfy({ $0.timeline.allSatisfy { $0.consequence == .saved } && $0.firstOrbit != nil })
        else { print("FAIL intervention"); exit(1) }
        let active = Set(events.map(\.kind))
        let eras = Set(events.map(\.prior))
        if count >= 400 {
            guard active.count == Calamity.allCases.count, eras.count == Era.allCases.count, regions.count == Homeland.allCases.count,
                  Set(events.map(\.consequence)) == Set(Consequence.allCases), !first.isEmpty else {
                print("FAIL incomplete coverage")
                exit(1)
            }
        }
        print("PASS \(count) runs × 600 days · seeds \(start)...\(start+count-1) · \(slots) workers · \(time.duration(to:.now))")
        print("reloads=\(count) events=\(events.count) regions=\(regions.count) reborn=\(results.map(\.reborn).reduce(0,+)) regained=\(results.map(\.recovered).reduce(0,+)) relaunched=\(results.map(\.reorbited).reduce(0,+))")
        print("unassisted orbit=\(first.count)/\(blind.count) median day=\(first.isEmpty ? 0 : first[first.count/2]) assisted=\(sheltered.count)")
        for kind in Calamity.allCases { print(kind.rawValue,events.filter { $0.kind == kind }.count) }
        for result in Consequence.allCases { print(result.rawValue,events.filter { $0.consequence == result }.count) }
        for era in Era.allCases { print(era.title,events.filter { $0.prior == era }.count) }
    }
}
