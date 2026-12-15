import Foundation

public enum Pace: String, CaseIterable, Codable, Sendable, Identifiable {
    case half = "0.5×", normal = "1×", four = "4×", sixteen = "16×", tour = "十分钟漫游"
    public var id: Self { self }
    public func multiplier(_ world: World) -> Double {
        switch self {
        case .half: 0.5
        case .normal: 1
        case .four: 4
        case .sixteen: 16
        case .tour:
            if world.disaster != nil { 10 }
            else if world.hasLaunched { 1 }
            else { [8, 48, 60, 69, 78, 53][world.era.rawValue] }
        }
    }
}

/// Temporary speed under the pointer. It never changes saved preferences.
/// Even the highest stop fits the driver's half-second 240-tick budget.
public enum MomentaryPace: Int, Sendable {
    case hold = 0, four = 4, sixteen = 16, sixtyFour = 64, ninetySix = 96
    public init(drag: Double) {
        switch drag {
        case 78...: self = .ninetySix
        case 48...: self = .sixtyFour
        case 22...: self = .sixteen
        case 6...: self = .four
        default: self = .hold
        }
    }
}

/// Fixed 5 Hz update. A slow display never changes the order of the simulation.
/// Environment changes are supplied explicitly and captured with historical frames.
extension World {
    public mutating func step(commands: [Cast] = [], override weatherOverride: Weather? = nil,
                              allowLaunch: Bool = true, crises: CrisisRate? = nil) {
        if listening != nil { stepRadio(); return }
        for command in commands { perform(command) }
        tick += 1
        let newDay = (tick - dawn).isMultiple(of: Self.ticksPerDay)
        if newDay { changeWeather(override:weatherOverride) }
        else { weather = weatherOverride ?? simulatedWeather }
        if windTicks > 0 { windTicks -= 1 }
        for i in tiles.indices {
            if tiles[i].rain > 0 { tiles[i].rain -= 1 }
            if tiles[i].fire > 0 { tiles[i].fire = weather.isWet ? 0 : tiles[i].fire-1 }
            if tiles[i].shield > 0 { tiles[i].shield -= 1 }
            if newDay && !tiles[i].ground.water && disaster == nil {
                // A single city observation (or pinned rain) can span hundreds
                // of accelerated days. Fields drain between irrigation cycles.
                let incoming = weather.isWet && (weatherOverride == nil || day % 3 == 1)
                let wet = incoming || tiles[i].rain > 0
                let target = (5...9).contains(i) ? 59 : 42
                let water = tiles[i].moisture + (wet ? 7 : -2) + (tiles[i].moisture < target ? 3 : -1)
                tiles[i].moisture = max(0, min(100,water))
                if tiles[i].vegetation < 96 {
                    tiles[i].vegetation = min(96, tiles[i].vegetation + (wet ? 6 : 2))
                }
                if tiles[i].crater > 3 { tiles[i].crater -= 1 }
            }
        }
        if disaster != nil { recover(); return }
        if let crises {
            if crises == .peaceful && threat?.induced != true { crisis = nil }
            else if advanceCrisis(crises) { return }
        }
        movePeople()
        tendFlock()
        if newDay {
            familiesGrow()
            settleDay()
        }
        if launchReady && allowLaunch { launch() }
    }

    /// Desktop sleep and offline development do not advance animations or real weather.
    /// Skip at most two standard hours and wait at the launchpad for the player's return.
    @discardableResult public mutating func offline(seconds: Double) -> Int {
        guard listening == nil, seconds.isFinite && seconds > 0 else { return 0 }
        let limit = Int(min(7200, seconds) * 5)
        let start = tick
        for _ in 0..<limit {
            guard !launchReady, threat == nil else { break }
            step(allowLaunch: false)
        }
        return tick - start
    }
}

/// Tracks fractional ticks only. Never use Date() to advance active desktop time.
public struct Driver: Sendable {
    public private(set) var pending: Double = 0
    // Hold at most one outgoing state for one display update. Era changes only
    // occur at a day boundary. Ordinary steps need no copy-on-write snapshot.
    public private(set) var outgoing: World?
    public private(set) var beforeCrisis: World?
    public init() {}
    @discardableResult public mutating func advance(_ world: inout World, elapsed: Double,
                                                    pace: Pace, weather: Weather? = nil,
                                                    allowLaunch: Bool = true, budget: Int = 240,
                                                    momentary: MomentaryPace? = nil, crises: CrisisRate? = nil) -> Int {
        outgoing = nil
        beforeCrisis = nil
        guard elapsed > 0, elapsed.isFinite, budget>0, momentary != .hold else { return 0 }
        if let signal = world.listening {
            guard !signal.paused else { return 0 }
            // The expedition has its own speed. Even a 96× world cannot
            // skip the arrival, tuning window, or the final decision.
            let fast = signal.hurrying
            pending += min(0.5,elapsed) * (fast ? 20 : 5)
            let count = min(Int(pending),budget)
            pending -= Double(count)
            for i in 0..<count {
                world.stepRadio()
                if world.listening?.phase != signal.phase {
                    pending = 0
                    return i+1
                }
            }
            return count
        }
        let normal = pace.multiplier(world)
        let danger = crises != nil && (crises != .peaceful || world.threat?.induced == true)
        let warned = world.threat?.sheltered == false && danger
        // The one-shot 96× drag must not skip the write barrier by creating
        // and resolving a warning in a single uncheckpointed display frame.
        let requested = momentary.map { Double($0.rawValue) } ?? normal
        let scale = warned ? min(1,normal) : requested
        pending += min(0.5,elapsed) * 5 * scale
        let n = min(Int(pending), budget)
        pending -= Double(n)
        for i in 0..<n {
            let boundary = (world.tick - world.dawn + 1).isMultiple(of: World.ticksPerDay)
            let imminent = danger && world.expectsCrisis
            let prior = (boundary || imminent) && world.disaster == nil ? world : nil
            if imminent { beforeCrisis = prior }
            world.step(override:weather,allowLaunch:allowLaunch,crises:crises)
            if let prior, world.era != prior.era { outgoing = prior }
            // Give an unassisted player the full warning even in a fast tour.
            if imminent || (!warned && world.warningTicks == CrisisClock.warning && crises != nil) {
                return i+1
            }
        }
        return n
    }
}
