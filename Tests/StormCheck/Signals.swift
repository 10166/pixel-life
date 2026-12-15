import Foundation
import WorldCore

private struct BadSignal: Error, CustomStringConvertible {
    let key: Int
    let part: String
    var description: String { "radio seed \(key) · \(part)" }
}

/// A fresh control bay for each rescue. The live clock, random stream and
/// residents must match the control both at hang-up and one full day later.
private struct Signals: Sendable {
    var messages = 0
    var automatic = 0
    var mornings = 0
    var waits = 0
    var coverage: Set<Int> = []
    static let orders: [[Refuge]] = [
        [.tram,.garden,.relay], [.tram,.relay,.garden], [.garden,.tram,.relay],
        [.garden,.relay,.tram], [.relay,.tram,.garden], [.relay,.garden,.tram]
    ]
    static let reloadAt: [LastLight.Phase] = [.incoming,.home,.outbound,.searching,.escort,.decision,.dawn]

    mutating func visit(_ key: Int) throws {
        let era = Era.allCases[key%6], shore = Homeland.allCases[(key/6)%3]
        let order = Self.orders[(key/18)%6], mask = (key/108)%8
        let ending = SafeHaven.allCases[(key/864)%2]
        let point = Self.reloadAt[key%7]
        let auto = order == Self.orders[0]
        let expected = order.enumerated().compactMap { mask & (1 << $0.offset) != 0 ? $0.element : nil }
        var w = World.showcase(era,seed:UInt64(key),population:6+key%43,homeland:shore)
        for _ in 0..<(key%91) { w.step() }
        var control = w
        var reloaded = false
        func issue(_ label: String) -> BadSignal { BadSignal(key:key,part:label) }
        guard w.radio(.connect) else { throw issue("unanswered") }
        if !auto { w.radio(.automatic) }
        for _ in 0..<2_500 {
            guard let s = w.listening, s.region == shore else { throw issue("interrupted") }
            if s.phase == point && !reloaded {
                // Persist a partial dial lock as well as arrivals and endings.
                if point != .searching || s.age >= 2 {
                    guard w.radio(.pause), w.radio(.disconnect) else { throw issue("hang up") }
                    let store = GameFile(world:w)
                    let codec = PropertyListEncoder()
                    codec.outputFormat = .binary
                    let read = try SaveStore.decode(codec.encode(store))
                    guard store == read else { throw issue("partial save") }
                    w = read.world
                    guard w.radio(.connect), w.radio(.pause), w.listening == s else { throw issue("resume") }
                    reloaded = true
                }
            }
            if s.phase == .dawn { break }
            switch s.phase {
            case .home where !auto:
                guard w.radio(.depart(order[s.rescued.count])) else { throw issue("departure") }
            case .searching where s.age == 0:
                if mask & (1 << s.rescued.count) != 0 {
                    let offset = key%73-36
                    guard w.radio(.tune(s.frequency+offset)) else { throw issue("dial") }
                }
            case .decision:
                guard w.radio(.finish(ending)) else { throw issue("choice") }
            default: break
            }
            w.step(crises:.frequent)
        }
        guard let result = w.listening, result.ending == ending, result.atHome == 8, result.rescued == order,
              result.heard == expected, reloaded, w.radio(.disconnect), w.isConsistent,
              w.journal.lazy.filter({ $0.radio != nil }).count == 5, sameDay(w,control) else { throw issue("outcome") }
        let closed = w.lastLight
        for _ in 0..<World.ticksPerDay {
            w.step(crises:.usual)
            control.step(crises:.usual)
        }
        guard sameDay(w,control,extraEntries:5), w.lastLight == closed, w.isConsistent else {
            throw issue("next day valid=\(w.isConsistent) closed=\(w.lastLight == closed) dice=\(w.dice == control.dice) people=\(w.people == control.people) economy=\(w.economy == control.economy) tiles=\(w.tiles == control.tiles) dog=\(w.dog == control.dog) flock=\(w.flock == control.flock) warning=\(w.threat == control.threat) weather=\(w.weather == control.weather)")
        }
        messages += result.heard.count
        automatic += auto ? 1 : 0
        waits += result.elapsed
        mornings += ending == .lights ? 1 : 0
        coverage.insert(key%1_728)
    }
}

func checkRadio(count: Int, start: Int, workers: Int) async throws {
    let time = ContinuousClock.now
    let all = try await withThrowingTaskGroup(of:Signals.self) { group in
        for worker in 0..<workers {
            group.addTask {
                var totals = Signals()
                for key in stride(from:start+worker,to:start+count,by:workers) {
                    try Task.checkCancellation()
                    try totals.visit(key)
                }
                return totals
            }
        }
        var total = Signals()
        for try await r in group {
            total.messages += r.messages
            total.automatic += r.automatic
            total.mornings += r.mornings
            total.waits += r.waits
            total.coverage.formUnion(r.coverage)
        }
        return total
    }
    print("PASS \(count) rescues + \(count) controls · seeds \(start)...\(start+count-1) · \(workers) workers · \(time.duration(to:.now))")
    print("coverage=\(all.coverage.count)/1728 automatic=\(all.automatic) reloads=\(count) messages=\(all.messages) lights=\(all.mornings) passage=\(count-all.mornings) ticks=\(all.waits)")
}
