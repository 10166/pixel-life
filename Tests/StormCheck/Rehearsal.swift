import Foundation
import WorldCore

/// Predict coverage before spending ninety minutes on a display-clock run.
/// Warnings always cost 25 seconds. Rendering variance can shift the finish by
/// a couple of frames, so only choose a case that covers the events early.
private struct Rehearsal: Sendable {
    let seed: UInt64
    var events = 0
    var causes = Set<Calamity>()
    var outcomes = Set<Consequence>()
    var places = Set<Homeland>()
    var covered = false
}

private func rehearse(_ seed: UInt64) -> Rehearsal {
    var result = Rehearsal(seed:seed)
    var world = World.showcase(.orbital,seed:seed)
    var cost = 0
    while cost < 80*5100 {
        // Both the live warning and the search use the normal 5 Hz clock.
        cost += (world.threat?.sheltered == false || world.listening != nil) ? 16 : 1
        world.step(crises:.frequent)
        if let trace = world.crisisTrace, trace.tick == world.tick {
            result.events += 1
            result.causes.insert(trace.kind)
            result.outcomes.insert(trace.consequence)
            result.places.insert(world.homeland)
        }
    }
    result.covered = result.causes.count == Calamity.allCases.count && result.places.count == 3 &&
        result.outcomes == [.damage,.retreat,.collapse,.extinction] && world.isConsistent
    return result
}

func stormRehearsal(count: Int, start: Int, workers: Int) async {
    guard start<=Int.max-count else { exit(64) }
    let samples = await withTaskGroup(of:[Rehearsal].self,returning:[Rehearsal].self) { group in
        for i in 0..<workers {
            group.addTask {
                stride(from:start+i,to:start+count,by:workers).map { rehearse(UInt64($0)) }
            }
        }
        var rows = [Rehearsal]()
        for await partial in group { rows += partial }
        return rows.sorted { $0.seed < $1.seed }
    }
    let ready = samples.filter(\.covered)
    print("Native 16× candidates with all calamities and all regions: \(ready.count)/\(count)")
    for row in ready.prefix(5) { print("seed=\(row.seed) crises=\(row.events)") }
}
