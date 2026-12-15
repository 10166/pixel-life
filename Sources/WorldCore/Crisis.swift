import Foundation

public enum CrisisRate: String, Codable, CaseIterable, Sendable, Identifiable {
    case peaceful = "平静岁月", usual = "偶有风波", frequent = "风云变幻"
    public var id: Self { self }
    public var description: String {
        switch self {
        case .peaceful: "不再发生随机灾变，仍可手动施法。"
        case .usual: "通常间隔数十日。重建期间风险较低。"
        case .frequent: "通常几天到十几天一次，更容易倒退或进入新纪。"
        }
    }
}

public enum Calamity: String, CaseIterable, Codable, Sendable, Identifiable {
    case flood = "洪水", quake = "地震", fire = "山火", drought = "大旱"
    case war = "战争", blackout = "电网瘫痪", runawayAI = "AI 失控", solar = "太阳风暴"
    public var id: Self { self }

    public var earliest: Era {
        switch self {
        case .flood,.quake,.fire,.drought: .camp
        case .war: .village
        case .blackout,.solar: .electric
        case .runawayAI: .electric
        }
    }
    public func possible(in world: World) -> Bool {
        world.era >= earliest && (self != .runawayAI || world.era == .orbital || world.economy.known.contains(.computation))
    }

    public var sign: String {
        switch self {
        case .flood: "渡口的水尺只剩一格露在外面。"
        case .quake: "井水忽然变浑，屋梁沙沙落灰。"
        case .fire: "西边飘来灰烬，鸟群绕开了树林。"
        case .drought: "田里的泥裂开了，最后一眼泉水只剩细流。"
        case .war: "商队匆忙折返，边境来信让旅人暂缓出发。"
        case .blackout: "街灯一排排暗下去，电车停在桥头。"
        case .runawayAI: "调度程序不停重写时刻表，空车在站台间往返。"
        case .solar: "白昼出现了极光，测控台收到一串杂音。"
        }
    }
    public var scar: String {
        switch self {
        case .flood: "大水越过渡口，账本和晒谷架顺流漂走。"
        case .quake: "地面猛烈起伏，街巷断成几段。"
        case .fire: "山火扫过林缘，工坊只剩焦黑的梁柱。"
        case .drought: "河床干涸，居民拆下水车，带着种子寻找水源。"
        case .war: "战乱截断了商路，居民合上铺门，带着家人迁往河湾。"
        case .blackout: "整座城停了电。工人摸黑找出封存的手摇机。"
        case .runawayAI: "失控的调度系统封存了图纸。居民重拾纸笔，抄下还记得的工序。"
        case .solar: "太阳风暴打断了地面的联络，旧卫星在寂静中继续绕行。"
        }
    }
    public var remedy: Spell {
        switch self {
        case .fire,.drought: .rain
        case .flood: .wind
        case .quake,.war,.runawayAI,.blackout,.solar: .shield
        }
    }
    public var symbol: String {
        switch self {
        case .flood: "water.waves"
        case .quake: "waveform.path.ecg"
        case .fire: "flame"
        case .drought: "sun.max"
        case .war: "flag"
        case .blackout: "bolt.slash"
        case .runawayAI: "cpu"
        case .solar: "sun.haze"
        }
    }
}

public enum Consequence: String, Codable, Sendable, CaseIterable {
    case saved = "化险为夷", damage = "受损", retreat = "倒退一代", collapse = "倒退两代", extinction = "开启新纪"
    var lost: Int { self == .collapse ? 2 : self == .retreat ? 1 : 0 }
}

public struct Threat: Codable, Sendable, Equatable {
    public let kind: Calamity
    public let tile: Int
    public let consequence: Consequence
    public internal(set) var sheltered = false
    public internal(set) var induced: Bool?
    public var instruction: String { sheltered ? "已护住河岸" : "用「"+kind.remedy.rawValue+"」守护这里" }
}

public struct CrisisTrace: Codable, Sendable, Equatable {
    public let tick, tile: Int
    public let kind: Calamity
    public let consequence: Consequence
    public let prior: Era
}

struct CrisisClock: Codable, Sendable, Equatable {
    var dice: Dice
    var rate: CrisisRate
    var remaining: Int
    var omen: Threat?
    var cause: Int?
    static let warning = 125

    init(seed: UInt64, epoch: Int, rate: CrisisRate) {
        dice = Dice(seed:seed ^ (UInt64(epoch) &* 0x58A3_AADE_79B8_44BF) ^ 0x3254_6E01_CDD8_BF6D)
        self.rate = rate
        remaining = 0
        reset(first:true)
    }
    mutating func reset(first: Bool = false, rebuilding: Bool = false, orbit: Bool = false) {
        let days: Int
        switch rate {
        case .peaceful: days = 90
        case .usual: days = orbit ? 8+dice.pick(19) : (first ? 2+dice.pick(68) : 48+dice.pick(69))
        case .frequent: days = first ? 1+dice.pick(8) : 4+dice.pick(14)
        }
        let grace = rebuilding ? (rate == .frequent ? 12 : 28) : 0
        remaining = (days+grace)*World.ticksPerDay + dice.pick(World.ticksPerDay)
        omen = nil
        cause = nil
    }
    var valid: Bool {
        guard (1...100_000).contains(remaining), (0...1_000_000_000_000).contains(cause ?? 0) else { return false }
        if let omen { return remaining <= Self.warning && (0..<24).contains(omen.tile) && omen.consequence != .saved }
        return remaining > Self.warning
    }
}

extension World {
    public var threat: Threat? { crisis?.omen }
    public var warningTicks: Int { threat == nil ? 0 : crisis?.remaining ?? 0 }
    public var expectsCrisis: Bool { threat?.sheltered == false && warningTicks == 1 }
    public var activeTrace: CrisisTrace? {
        guard let trace = crisisTrace, tick >= trace.tick, tick-trace.tick < 150 else { return nil }
        return trace
    }
    public var warningMessage: String? {
        guard let threat else { return nil }
        let risk = nightWarning ? " · 全城将断电" : ""
        return threat.kind.rawValue+risk+" · "+tiles[threat.tile].name+"　"+threat.instruction
    }

    /// A player can deliberately stress a wet traction substation. A normal
    /// lightning strike, a grounded line or an earlier era will not do it.
    public var stationVulnerable: Bool {
        era >= .electric && disaster == nil && listening == nil && threat == nil && people.count >= 8 &&
        tiles[Self.stationTile].shield == 0 && tiles[Self.stationTile].rain > 0
    }

    mutating func overloadStation(after spell: Int) {
        guard stationVulnerable else { return }
        var clock = crisis ?? CrisisClock(seed:seed,epoch:epoch,rate:.usual)
        clock.remaining = CrisisClock.warning
        clock.omen = Threat(kind:.blackout,tile:Self.stationTile,consequence:.damage,induced:true)
        clock.cause = record(.crisis,"预警 · 北门电网过载","暴雨中的落雷击中了北门站。及时庇护可以阻止停电。",
                             at:Self.stationTile,cause:spell,capture:true,calamity:.blackout)
        crisis = clock
    }

    /// A separate saved generator governs all timing, causes and severity.
    /// There is no draw from the production/weather stream.
    public mutating func setCrisisRate(_ rate: CrisisRate) {
        if rate == .peaceful { if threat?.induced != true { crisis = nil }; return }
        guard disaster == nil else { return }
        if var clock = crisis {
            if clock.rate != rate {
                clock.rate = rate
                if clock.omen == nil { clock.reset(orbit:hasLaunched) }
                crisis = clock
            }
        } else {
            var clock = CrisisClock(seed:seed,epoch:epoch,rate:rate)
            if hasLaunched { clock.reset(orbit:true) }
            crisis = clock
        }
    }

    mutating func prepareThreat(_ clock: inout CrisisClock) -> Threat {
        var choices = Calamity.allCases.filter { $0.possible(in:self) }
        if weather == .storm || weather == .rain { choices.append(.flood) }
        if let last = crisisTrace?.kind { choices.removeAll { $0 == last } }
        let kind = choices[clock.dice.pick(choices.count)]
        let place: Int
        switch kind {
        case .fire: place = 2+clock.dice.pick(3)
        case .flood: place = Self.fordTile
        case .drought: place = route == .pasture ? 2 : 8
        case .war: place = era == .village ? 12 : Self.stationTile
        case .blackout: place = 18
        case .runawayAI: place = 17
        case .solar: place = 20
        case .quake: place = era == .camp ? economy.campTile : 10+clock.dice.pick(8)
        }
        let risk = clock.dice.pick(100)
        let severe = clock.rate == .frequent || hasLaunched
        let loss: Consequence
        if risk < (severe ? 11 : 2) { loss = .extinction }
        else if era >= .kingdom && risk < (severe ? 34 : 10) { loss = .collapse }
        else if era > .camp && risk < (severe ? 76 : 32) { loss = .retreat }
        else { loss = .damage }
        return Threat(kind:kind,tile:place,consequence:loss,sheltered:tiles[place].shield>0)
    }

    /// The warning lasts 25 seconds at 1×. A matching intervention protects
    /// the site until this event resolves, even if the regular spell expires.
    mutating func shelter(from cast: Cast) {
        guard let threat, !threat.sheltered, cast.range.contains(threat.tile),
              cast.spell == .shield || cast.spell == threat.kind.remedy else { return }
        crisis?.omen?.sheltered = true
    }

    /// Return true when a destructive transition consumed this step.
    mutating func advanceCrisis(_ rate: CrisisRate) -> Bool {
        if crisis?.rate != rate && threat?.induced != true { setCrisisRate(rate) }
        guard var clock = crisis else { return false }
        clock.remaining -= 1
        if clock.remaining == CrisisClock.warning {
            let warning = prepareThreat(&clock)
            clock.omen = warning
            clock.cause = record(.crisis,"预警 · "+warning.kind.rawValue,
                                 warning.kind.sign+warning.instruction+"。",at:warning.tile,capture:true,calamity:warning.kind)
        }
        if clock.remaining > 0 { crisis = clock; return false }
        guard let event = clock.omen else { crisis = nil; return false }
        let result: Consequence = event.sheltered ? .saved : event.consequence
        let cause = clock.cause
        clock.reset(rebuilding:result.lost>0,orbit:hasLaunched && result.lost==0)
        crisis = clock
        resolveCrisis(event.kind,at:event.tile,result:result,cause:cause,induced:event.induced == true)
        if rate == .peaceful { crisis = nil }
        return result != .saved
    }

    mutating func resolveCrisis(_ kind: Calamity, at tile: Int, result: Consequence, cause: Int?, induced: Bool = false) {
        let prior = era
        let place = tiles[tile].name
        crisisTrace = CrisisTrace(tick:tick,tile:tile,kind:kind,consequence:result,prior:prior)
        if result == .saved {
            record(.rescue,"守住了"+place,"预警传遍河岸。相邻的几户人家轮流守夜，等到危险过去。",
                   at:tile,cause:cause,capture:true,calamity:kind)
            return
        }
        if result == .extinction { extinguish(at:tile,from:kind,cause:cause); return }
        let dark = kind.opensFrequency && prior >= .electric && people.count >= 8 &&
            (nightMemory == nil || induced) && listening == nil
        let night = dark ? Nightfall(self,fault:tile,witness:cause ?? 0,prior:prior) : nil
        let loss = min(result.lost,era.rawValue)
        food = max(people.count*2,food*2/3)
        if kind == .fire { tiles[tile].fire = 42 }
        if kind == .drought { tiles[tile].moisture = 4 }
        if kind == .flood { tiles[tile].moisture = 100; tiles[tile].rain = 90 }
        if kind == .quake { tiles[tile].crater = 9 }
        if kind == .fire || kind == .drought { tiles[tile].vegetation = 7 }
        if loss > 0 {
            rebuild(from:prior,to:Era(rawValue:prior.rawValue-loss)!)
        } else {
            economy.research = economy.research*2/3
        }
        let title = loss == 0 ? place+"受损" : prior.title+" → "+era.title
        let story = loss == 0 ? "人们分出粮食，合力修补受损的街道。" : "幸存的居民正在靠旧手稿重建，已学过的工艺恢复得更快。"
        let effect = night == nil ? story : "北门站切到了备用电源。末班车停了，六位邻居没能回家。"
        let event = record(.crisis,kind.rawValue+" · "+title,kind.scar+effect,at:tile,cause:cause,
                           capture:true,calamity:kind,consequence:result)
        if let night { beginNight(night,cause:kind,event:event) }
    }

    private mutating func rebuild(from prior: Era, to target: Era) {
        // Keep the population, families, satellites, land, place names and
        // chronicle. Remove all technology and facilities above the new stage.
        let lost = economy.known.filter { $0.era >= target && $0 != .conductors }
        let archive = (economy.relearning ?? []) + lost
        let conductors = economy.protected && target > .camp
        if target == .camp {
            route = .undecided
            economy = Economy()
            economy.beds = max(8,people.count)
        } else {
            economy.known = economy.known.filter { $0.era < target && $0 != .conductors }
            if conductors { economy.known.append(.conductors) }
            economy.cityState = target > .village
            economy.launchedAtDay = nil
            economy.workers = 0
            economy.idleDays = 0
            economy.daysFed = 0
        }
        economy.relearning = Technology.allCases.filter { archive.contains($0) && !economy.known.contains($0) }
        hasLaunched = false
        launchReady = false
        prediction = nil
        era = target
        buildDistricts()
        chooseProject()
        let places = tiles.filter { $0.site == .home }.map(\.id)
        for i in people.indices {
            people[i].home = places[i % places.count]
            people[i].target = Self.center(people[i].home)
            people[i].job = .repair
            people[i].lockUntil = tick+15+i%11
            people[i].lastEvent = "从"+prior.title+"的手稿里找回了重建家园的办法。"
        }
        callDog()
    }
}

extension World {
    /// A private copy for the chronicle player. Keeping the original cause
    /// here avoids drawing a crater or summoning an asteroid for a flood.
    public func aftermath(of entry: Entry) -> World {
        var copy = self
        guard entry.kind == .extinction, disaster == nil, tiles.indices.contains(entry.tile) else { return copy }
        if let cause = entry.calamity { copy.extinguish(at:entry.tile,from:cause,cause:entry.cause) }
        else { copy.perform(Cast(.meteor,tile:entry.tile,held:1.5)) }
        return copy
    }
}
