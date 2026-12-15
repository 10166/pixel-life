import Foundation

/// The same desktop driver runs at both speeds, with no wall-clock waits.
/// Only the faster town reloads. Neither town receives a fixture or a spell.
private struct PaceTrial: Sendable {
    let seed: UInt64
    let limit: Int
    let events: Int
    let outages: [Int]
    let causes: [Calamity]

    struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    func compare() async throws -> String {
        var slow = World(seed:seed), fast = World(seed:seed)
        var normal = Driver(), quick = Driver()
        var preferences = Preferences()
        preferences.pace = .sixteen
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        var blackouts = [Int](), reasons = [Calamity](), generations = Set<Int>()
        var warnings = 0, incidents = 0, mornings = 0, saves = 0, comparisons = 0
        var firstOrbit: Int?, nextEpoch: Int?

        func require(_ ok: Bool, _ detail: String) throws {
            if !ok {
                throw Failure(description:"seed=\(seed) tick=\(slow.tick)/\(fast.tick) \(detail)")
            }
        }

        try require(slow.people.count == 6 && slow.era == .camp && Preferences().pace == .normal &&
                    preferences.crises == .usual, "unexpected initial town")
        while fast.tick < limit {
            let day = fast.day
            let phase = fast.listening?.phase
            let warning = fast.threat != nil
            let prior = fast.tick
            let count = quick.advance(&fast,elapsed:0.2,pace:preferences.pace,
                                      budget:limit-prior,crises:preferences.crises)
            try require((1...16).contains(count) && fast.tick == prior+count, "driver stalled or skipped")
            if warning || phase != nil { try require(count == 1, "skipped a warning or search tick") }
            for _ in 0..<count {
                let ticks = normal.advance(&slow,elapsed:0.2,pace:.normal,crises:.usual)
                try require(ticks == 1, "normal pace")
                if slow.hasLaunched && firstOrbit == nil { firstOrbit = slow.tick }
                if slow.epoch > 1 && nextEpoch == nil { nextEpoch = slow.tick }
                if slow.warningTicks == 125 {
                    warnings += 1
                    try require(slow.tick == fast.tick, "skipped start of warning")
                }
                if slow.crisisTrace?.tick == slow.tick {
                    incidents += 1
                    try require(slow.tick == fast.tick && normal.beforeCrisis?.tick == slow.tick-1,
                                "skipped disaster snapshot")
                }
            }
            try require(quick.beforeCrisis == normal.beforeCrisis, "different disaster snapshot")
            let changed = phase != fast.listening?.phase
            if phase == nil, let search = fast.listening {
                guard let town = search.origin, let cause = search.cause, let before = quick.beforeCrisis else {
                    throw Failure(description:"seed=\(seed) tick=\(fast.tick) rescue without a disaster")
                }
                try require(before.nightWarning && before.expectsCrisis && before.era >= .electric &&
                            before.era == town.prior && before.epoch == town.epoch &&
                            before.threat?.kind == cause && before.threat?.induced != true &&
                            town.tick == fast.tick && town.seed == seed && generations.insert(town.epoch).inserted,
                            "wrong town, cause or repeated outage")
                try require(town.crew.count == 8 && town.crew.allSatisfy(before.people.indices.contains) &&
                            town.crew.map({ before.people[$0].name }) == town.names, "different neighbors")
                blackouts.append(fast.tick)
                reasons.append(cause)
            } else if phase != nil && fast.listening == nil {
                try require(fast.nightMemory?.ending == .lights && fast.nightMemory?.atHome == 8 &&
                            fast.tick-2_075 == blackouts.last &&
                            fast.tiles[World.stationTile].shield == World.ticksPerDay, "recovery")
                mornings += 1
            }
            if changed || quick.beforeCrisis != nil {
                let date = Date(timeIntervalSinceReferenceDate:Double(fast.tick)/5)
                let checkpoint = GameFile(world:fast,preferences:preferences,date:date)
                var copy = try SaveStore.decode(encoder.encode(checkpoint))
                try require(copy.resume(at:date) == 0 && copy == checkpoint, "save differs after reload")
                fast = copy.world
                saves += 1
            }
            if changed || day != fast.day || warning != (fast.threat != nil) || fast.tick == limit {
                try require(fast == slow, "worlds diverged")
                comparisons += 1
            }
        }
        try require(warnings == events && incidents == events && blackouts == outages &&
                    reasons == causes && mornings == outages.count, "event sequence \(blackouts)")
        if seed == 1_206 {
            try require(firstOrbit == 206_550 && nextEpoch == 211_426, "orbit or rebirth")
        }
        return "PASS seed \(seed) · 1× = 16× · \(limit) ticks · \(comparisons) comparisons · \(saves) reloads · \(events) events · recoveries=\(mornings) at +2075 · outages=\(blackouts)"
    }
}

@main enum PaceCheck {
    static func main() async {
        do {
            async let first = PaceTrial(seed:1_206,limit:216_025,events:6,
                                        outages:[126_763],causes:[.solar]).compare()
            async let four = PaceTrial(seed:1_316,limit:994_600,events:28,
                                       outages:[130_338,384_327,604_294,971_662],
                                       causes:[.blackout,.runawayAI,.runawayAI,.solar]).compare()
            let results = try await [first,four]
            for result in results { print(result) }
        } catch {
            print("FAIL",error)
            exit(1)
        }
    }
}
