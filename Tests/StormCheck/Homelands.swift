import Foundation
import WorldCore

/// Same seed and actions, three independent towns. Only the Setouchi town
/// reloads midway. The journal and its pictures intentionally vary by coast.
func sameDay(_ a: World, _ b: World, extraEntries: Int = 0) -> Bool {
    guard a.dice == b.dice, a.tick == b.tick, a.dawn == b.dawn, a.epoch == b.epoch,
          a.era == b.era, a.food == b.food, a.route == b.route, a.weather == b.weather,
          a.economy == b.economy, a.satellites == b.satellites, a.hasLaunched == b.hasLaunched,
          a.threat == b.threat, a.warningTicks == b.warningTicks, a.crisisTrace == b.crisisTrace,
          a.disaster == b.disaster else { return false }
    guard a.people == b.people, a.flock == b.flock, a.tiles == b.tiles else { return false }
    if a.dog == b.dog { return true }
    // The dog keeps a pointer to its first successful return. After a radio
    // story this pointer moves by exactly the number of added journal rows.
    guard extraEntries > 0, let left = a.dog, let right = b.dog,
          let first = left.firstReturn, let other = right.firstReturn, first == other+extraEntries,
          let l = a.journal.first(where:{ $0.id == first }), let r = b.journal.first(where:{ $0.id == other }),
          l.kind == .rescue, r.kind == .rescue, l.tick == r.tick, l.text == r.text, l.radio == nil,
          let data = try? JSONEncoder().encode(left),
          var normalized = try? JSONSerialization.jsonObject(with:data) as? [String:Any] else { return false }
    normalized["firstReturn"] = other
    guard let changed = try? JSONSerialization.data(withJSONObject:normalized) else { return false }
    return (try? JSONDecoder().decode(Sheepdog.self,from:changed)) == right
}

private struct Divergence: Error, CustomStringConvertible {
    let seed: UInt64
    let day: Int
    let field: String
    var description: String { "seed \(seed) · day \(day) · \(field)" }
}

private struct Comparison: Sendable {
    var events = 0
    var rebirths = 0

    mutating func check(_ seed: UInt64) throws {
        var river = World(seed:seed,homeland:.jiangnan)
        var island = World(seed:seed,homeland:.setouchi)
        var coast = World(seed:seed,homeland:.pacific)
        for day in 1...600 {
            for _ in 0..<World.ticksPerDay {
                if seed%4 == 3, river.warningTicks == 29, let danger = river.threat {
                    let cast = Cast(danger.kind.remedy,tile:danger.tile)
                    river.perform(cast)
                    island.perform(cast)
                    coast.perform(cast)
                }
                river.step(crises:.usual)
                island.step(crises:.usual)
                coast.step(crises:.usual)
                if let event = river.crisisTrace, event.tick == river.tick {
                    guard event == island.crisisTrace, event == coast.crisisTrace else {
                        throw Divergence(seed:seed,day:day,field:"event")
                    }
                    events += 1
                }
            }
            if day == 267 {
                let file = GameFile(world:island)
                let encoder = PropertyListEncoder()
                encoder.outputFormat = .binary
                let restored = try SaveStore.decode(encoder.encode(file))
                guard restored == file else { throw Divergence(seed:seed,day:day,field:"reload") }
                island = restored.world
            }
            guard river.homeland == .jiangnan, island.homeland == .setouchi, coast.homeland == .pacific else {
                throw Divergence(seed:seed,day:day,field:"pinned homeland")
            }
            guard sameDay(river,island), sameDay(island,coast) else {
                throw Divergence(seed:seed,day:day,field:"daily state")
            }
        }
        rebirths += river.epoch-1
    }
}

func compareHomelands(count: Int, start: Int, workers: Int) async throws {
    let started = ContinuousClock.now
    let aggregate = try await withThrowingTaskGroup(of:Comparison.self) { group in
        for i in 0..<workers {
            group.addTask {
                var part = Comparison()
                for seed in stride(from:start+i,to:start+count,by:workers) {
                    try Task.checkCancellation()
                    try part.check(UInt64(seed))
                }
                return part
            }
        }
        var total = Comparison()
        for try await part in group {
            total.events += part.events
            total.rebirths += part.rebirths
        }
        return total
    }
    print("PASS \(count) seeds × 3 regions × 600 days · \(start)...\(start+count-1) · \(workers) workers · \(started.duration(to:.now))")
    print("matched events=\(aggregate.events) rebirths=\(aggregate.rebirths) reloads=\(count)")
}
