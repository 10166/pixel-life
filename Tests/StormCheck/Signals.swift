import Foundation
import WorldCore

private struct BadSignal: Error, CustomStringConvertible {
    let key: Int
    let part: String
    var description: String { "radio seed \(key) · \(part)" }
}

/// Each pair shares its grid failure and route. One is persisted while
/// paused, the other never stops. Match individual residents, tiles, gifts
/// and the complete simulation again one day after the power returns.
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
        let era: Era = key%2 == 0 ? .electric : .orbital
        let rate = CrisisRate.allCases[(key/2)%3], shore = Homeland.allCases[(key/6)%3]
        let order = Self.orders[(key/18)%6], mask = (key/108)%8
        let ending = SafeHaven.allCases[(key/864)%2]
        let point = Self.reloadAt[key%7]
        let auto = order == Self.orders[0]
        let expected = order.enumerated().compactMap { mask & (1 << $0.offset) != 0 ? $0.element : nil }
        var w = World.showcase(era,seed:UInt64(key),population:8+key%41,homeland:shore)
        for _ in 0..<(key%91) { w.step() }
        var reloaded = false
        func issue(_ label: String) -> BadSignal { BadSignal(key:key,part:label) }
        guard !w.radio(.answer), w.lastLight == nil else { throw issue("false signal") }
        w.perform(Cast(.rain,tile:World.stationTile))
        w.perform(Cast(.bolt,tile:World.stationTile))
        guard w.nightWarning else { throw issue("no warning") }
        var control = w
        for _ in 0..<125 { w.step(crises:rate); control.step(crises:rate) }
        guard let origin = w.listening?.origin, origin.tick == w.tick, origin.prior == era,
              origin.crew.map({ w.people[$0].name }) == origin.names else { throw issue("crew") }
        let food = w.food, city = w.people
        func both(_ order: RadioOrder) -> Bool { w.radio(order) && control.radio(order) }
        if !auto && !both(.automatic) { throw issue("automatic routing") }
        for _ in 0..<2_500 {
            guard let s = w.listening, s.region == shore else { throw issue("interrupted") }
            if s.phase == point && !reloaded {
                // Persist a partial dial lock as well as arrivals and endings.
                if point != .searching || s.age >= 2 {
                    guard w.radio(.pause) else { throw issue("pause") }
                    w.step(crises:rate)
                    let store = GameFile(world:w)
                    let codec = PropertyListEncoder()
                    codec.outputFormat = .binary
                    let read = try SaveStore.decode(codec.encode(store))
                    guard store == read else { throw issue("partial save") }
                    w = read.world
                    guard w.radio(.pause), w.listening == s, w == control else { throw issue("resume") }
                    reloaded = true
                }
            }
            if s.phase == .dawn { break }
            switch s.phase {
            case .home where !auto:
                guard both(.depart(order[s.rescued.count])) else { throw issue("departure") }
            case .searching where s.age == 0:
                if mask & (1 << s.rescued.count) != 0 {
                    let offset = key%73-36
                    guard both(.tune(s.frequency+offset)) else { throw issue("dial") }
                }
            case .decision:
                guard both(.finish(ending)) else { throw issue("choice") }
            default: break
            }
            w.step(crises:rate)
            control.step(crises:rate)
        }
        guard let result = w.listening, result.ending == ending, result.atHome == 8, result.rescued == order,
              result.heard == expected, reloaded, w.isConsistent, w == control, w.people == city,
              w.tick == origin.tick+result.elapsed, w.journal.lazy.filter({ $0.radio != nil }).count == 5
        else { throw issue("outcome") }
        if key%2 == 0, !both(.rebuild) { throw issue("rebuild") }
        for _ in 0..<230 where w.listening != nil { w.step(crises:rate); control.step(crises:rate) }
        guard w.listening == nil, w.nightMemory?.ending == ending, w == control, w.isConsistent,
              w.people.map(\.name) == city.map(\.name), origin.crew.allSatisfy({ w.people[$0].job == .repair }),
              w.tiles[World.stationTile].shield == (ending == .lights ? World.ticksPerDay : 0),
              w.food == food + (ending == .passage ? w.people.count+2*result.heard.count : 0)
        else { throw issue("rebuilding") }
        let closed = w.lastLight
        for _ in 0..<World.ticksPerDay { w.step(crises:rate); control.step(crises:rate) }
        guard w == control, w.lastLight == closed, w.isConsistent else { throw issue("next day") }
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
