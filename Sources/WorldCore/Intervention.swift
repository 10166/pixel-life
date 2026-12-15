import Foundation

public enum Spell: String, Codable, Sendable, CaseIterable, Identifiable {
    case rain = "聚雨", bolt = "落雷", grow = "生长", wind = "起风", shield = "庇护", meteor = "陨星"
    public var id: Self { self }
    public var symbol: String {
        switch self {
        case .rain: "cloud.rain.fill"
        case .bolt: "bolt.fill"
        case .grow: "leaf.fill"
        case .wind: "wind"
        case .shield: "shield.fill"
        case .meteor: "sparkles"
        }
    }
    public var hint: String {
        switch self {
        case .rain: "点击或横扫一段土地，雨水能灭火、滋养牧草"
        case .bolt: "点在地面上，引一道雷到这里"
        case .grow: "沿地面涂抹，草木会跟着你抽芽"
        case .wind: "轻轻一扫，吹散雾气，改变风向"
        case .shield: "选一段河岸，保护居民和旧物"
        case .meteor: "短按落小陨石，持续按满 1.5 秒再松开将终结本纪"
        }
    }
}

public struct Cast: Codable, Sendable, Equatable {
    public let spell: Spell
    public let start: Int
    public let end: Int
    public let held: Double
    public init(_ spell: Spell, tile: Int, from start: Int? = nil, held: Double = 0) {
        self.spell = spell
        self.start = min(23, max(0, start ?? tile))
        self.end = min(23, max(0, tile))
        self.held = max(0, held)
    }
    public var fatal: Bool { spell == .meteor && held >= 1.5 }
    public var range: ClosedRange<Int> {
        switch spell {
        case .rain, .grow, .wind, .shield:
            if start == end { return max(0, end-1)...min(23, end+1) }
            return min(start,end)...max(start,end)
        case .meteor, .bolt: return end...end
        }
    }
}

public struct Ruin: Codable, Sendable, Equatable {
    public let tile: Int
    public let site: Purpose
}

public struct Disaster: Codable, Sendable, Equatable {
    public let source: Int
    public let ruins: [Ruin]
    /// Optional so a v1 save made before travelling shockwaves still opens.
    public let epicenter: Int?
    public var origin: Int { epicenter ?? 12 }
    public var calamity: Calamity?
    public var age: Int = 0
    public static let recovery = 600
    public var stage: String {
        switch age {
        case ..<25: "尘埃落下"
        case ..<150: "寂静的河湾"
        case ..<300: "草木复绿"
        case ..<450: "飞鸟归来"
        default: "牧人将至"
        }
    }
}

public struct Relic: Codable, Sendable, Equatable {
    public let tile: Int
    public let era: Era
    public let epoch: Int
    public let name: String
    public let story: Int?
    public let route: Route?
}

extension World {
    /// Input is serialized by the host. Inputs never depend on the system clock
    /// inside the simulation, including the explicit duration of a destructive cast.
    public mutating func perform(_ cast: Cast) {
        guard listening == nil else { return }
        let id = cast.end
        let name = tiles[id].name
        if disaster != nil && ![.grow, .rain, .wind].contains(cast.spell) { return }
        let overload = cast.spell == .bolt && id == Self.stationTile && stationVulnerable
        shelter(from:cast)
        let kind = cast.spell.custom.rawValue
        var story: String
        var ceremony: Ceremony?
        switch cast.spell {
        case .rain:
            for i in cast.range {
                tiles[i].rain = 90
                tiles[i].moisture = min(100, tiles[i].moisture + 27)
                tiles[i].fire = 0
                tiles[i].vegetation = min(100, tiles[i].vegetation + 25)
                if tiles[i].crater > 0 && localLegend == 11 { alternateLegend = true }
            }
            if localLegend == 1 && cast.range.contains(Self.fordTile) { alternateLegend = true }
            if localLegend == 6 && cast.range.overlaps(21...23) { alternateLegend = true }
            if let age = disaster?.age { disaster?.age = min(600,age+65) }
            if route == .undecided {
                if id < 5 { economy.flockVotes += 2 }
                else if (5...9).contains(id) { economy.farmVotes += 2 }
            }
            if disaster == nil && cast.range.overlaps(0...4) {
                for i in flock.indices {
                    flock[i].target = Self.center(3) + Double(i%4-2)*0.006
                    flock[i].nextChoice = tick + 85
                    flock[i].grazing = false
                }
                if !ribbon && era == .camp {
                    ribbon = true
                    ceremony = .ribbon
                    economy.springObserved = year
                    callChildrenToTree()
                } else if ribbon && season == 0 && economy.springObserved != year {
                    celebrateSpring()
                }
            }
            story = id < 5 ? "牧草发了新芽，" + shepherdName + "赶着羊群来吃草。" :
                "河岸的种子喝饱了水，农人开始测量水位。"
            if ceremony == .ribbon {
                story += (people.first { $0.child }?.name ?? "小牧人") + "把红布系在老树上。"
            }
            if tiles[id].moisture >= 95 && !tiles[id].ground.water { story += "低处积起了一小片水。" }
        case .bolt:
            economy.strikeCount += 1
            if overload {
                story = "北门站的线路过载了！在倒计时结束前庇护车站，可以保住全城的灯。"
            } else if tiles[id].shield > 0 || economy.protected {
                if economy.protected { ceremony = .grid }
                story = economy.protected ? "闪电沿导体流进储能站，街灯顺次亮起。" : "雷光被庇护的穹顶拦了下来。"
            } else if tiles[id].ground.water || tiles[id].rain > 0 {
                story = "一声雷鸣，水面泛起一圈金光。"
            } else {
                tiles[id].fire = 42
                tiles[id].vegetation = max(0, tiles[id].vegetation - 32)
                story = "屋顶冒起烟。工匠画下雷光落下的方向，准备研究防雷。"
                if localLegend == 8 && (7...9).contains(id) { alternateLegend = true }
            }
        case .grow:
            for i in cast.range where !tiles[i].ground.water {
                tiles[i].vegetation = min(100, tiles[i].vegetation + 53)
                tiles[i].fertility = min(100, tiles[i].fertility + 14)
                tiles[i].fire = 0
            }
            if let age = disaster?.age { disaster?.age = min(600,age+39) }
            story = "新芽顶开了土，最先来的鸟把种子带去了别处。"
        case .wind:
            windTicks = 65
            windDirection = cast.end < cast.start ? -1 : 1
            if era == .camp && (weather == .mist || cast.range.contains(3)) {
                alternateBell = true
                if simulatedWeather == .mist { simulatedWeather = .clear }
                weather = .clear
            }
            if [2,4,5].contains(localLegend) { alternateLegend = true }
            story = alternateBell ? "雾散了，孩子决定把铜铃留给磨坊。" : "旗子换了方向，鸟群飞向下一个山口。"
        case .shield:
            for i in cast.range { tiles[i].shield = 450; tiles[i].fire = 0 }
            story = "一层薄光罩住河岸，直到下一个模拟日。"
        case .meteor:
            if cast.fatal {
                extinguish(at: id)
                return
            }
            if tiles[id].shield > 0 {
                story = "小陨石在穹顶上碎成一把星尘。"
            } else {
                tiles[id].crater = min(20, tiles[id].crater + 11)
                tiles[id].vegetation = 0
                tiles[id].fire = 16
                tiles[id].fertility = min(100, tiles[id].fertility + 6)
                story = "小陨石砸出浅坑。积上雨水，这里也许会迎来萤火虫。"
                if localLegend == 3 { alternateLegend = true }
            }
        }
        if cast.spell == .rain { story += inviteTrade(cast) }
        let same = tiles[id].miracle == kind
        let preceding = same ? journal.last { $0.tile == id && $0.cast?.spell == cast.spell }?.id : nil
        let key = record(cast.spell == .meteor ? .impact : .miracle, name + " · " + cast.spell.rawValue,
                         story,at:id,cause:preceding,capture:true,cast:cast,ceremony:ceremony)
        if ceremony == .ribbon { economy.ribbonCause = key }
        if cast.spell == .rain && route == .undecided && id < 10 { economy.latestRain = key }
        if cast.spell == .bolt || cast.spell == .meteor {
            economy.hazardIDs.append(key)
            economy.hazardIDs = Array(economy.hazardIDs.suffix(3))
        }
        tiles[id].repeats = same ? tiles[id].repeats + 1 : 1
        tiles[id].miracle = kind
        if tiles[id].repeats == 3 && tiles[id].memory != kind {
            tiles[id].memory = kind
            let custom = cast.spell.custom
            let origin = custom.origin(at:name)
            record(.tradition,"人们把这里叫作「" + kind + "」",origin,at:id,cause:key,capture:true,
                   ceremony:disaster == nil ? .custom : nil,placeCustom:custom)
        }
        for i in people.indices where cast.range.contains(Self.tile(at: people[i].x)) {
            people[i].lockUntil = 0
            people[i].lastEvent = story
        }
        meetingAfter(cast,event:key)
        if overload { overloadStation(after:key) }
    }

    mutating func extinguish(at tile: Int, from calamity: Calamity? = nil, cause: Int? = nil) {
        crisis = nil
        if calamity == nil { crisisTrace = nil }
        // A point shield spans three tiles. Preserve the place the player
        // actually touched, falling back to the nearest protected bit of land.
        let center = journal.last { $0.epoch == epoch && $0.cast?.spell == .shield }?.tile ?? tile
        let sanctuary = tiles.filter { $0.shield > 0 && !$0.ground.water }.min {
            abs($0.id-center) < abs($1.id-center)
        }
        let place = sanctuary?.id ??
            (era == .orbital ? Self.launchTile : (tiles.first { $0.site == .landmark }?.id ?? economy.campTile))
        if finds == nil && relic != nil { finds = collection }
        let inherited = sanctuary != nil || alternateLegend ? localLegend : 0
        let item = Keepsake.item(era:era,legend:inherited).name
        let headline = "第 \(epoch) 纪 · "+(calamity?.rawValue ?? "星落")
        let detail = calamity?.scar ?? ("陨星落在"+tiles[tile].name+"。")
        let key = record(.extinction,headline,detail+"灯火熄灭，只留下"+item+"。",at:tile,cause:cause,
                         capture:true,calamity:calamity,consequence:calamity == nil ? nil : .extinction)
        relic = Relic(tile:place,era:era,epoch:epoch,name:item,story:inherited,route:route)
        let ruins = tiles.compactMap { t in t.site.map { Ruin(tile: t.id, site: $0) } }
        disaster = Disaster(source:key,ruins:ruins,epicenter:tile,calamity:calamity)
        for i in tiles.indices {
            tiles[i].site = nil
            tiles[i].rain = 0
            tiles[i].fire = 0
            tiles[i].vegetation = tiles[i].shield > 0 ? 50 : 0
        }
        if calamity == nil || calamity == .quake {
            tiles[tile].crater = 20
            tiles[tile].altitude = max(0,tiles[tile].altitude-1)
        }
        people = []
        flock = []
        dog = nil
        food = 0
        launchReady = false
        windTicks = 0
        prediction = nil
    }

    mutating func recover() {
        guard var state = disaster else { return }
        state.age += 1
        if state.age >= 150 && state.age.isMultiple(of: 10) {
            for i in tiles.indices where !tiles[i].ground.water {
                tiles[i].vegetation = min(100, tiles[i].vegetation + 1 + dice.pick(3))
            }
        }
        if state.age >= 450 && flock.isEmpty {
            flock = [Sheep(id: 0, x:0.135), Sheep(id: 1, x:0.15)]
        }
        if state.age < Disaster.recovery { disaster = state; return }

        let old = epoch
        crisisTrace = nil
        epoch += 1
        dawn = tick
        // The previous epoch's weather deadline was relative to its own dawn.
        weatherUntilDay = 2
        disaster = nil
        era = .camp
        route = .undecided
        economy = Economy()
        hasLaunched = false
        let inheritedStory = relic?.story ?? 0
        if inheritedStory > 0 { localLegend = inheritedStory }
        else if !satellites.isEmpty && old == satellites.first { localLegend = 10 }
        else { localLegend = 1 + dice.pick(11) }
        alternateLegend = satellites.isEmpty && localLegend == 10
        alternateBell = false
        ribbon = tiles[3].memory == "雨树"
        for i in tiles.indices { tiles[i].shield = 0 }
        let safe = [11,10,8,2,15].first { tiles[$0].vegetation >= 15 && tiles[$0].crater == 0 } ?? 7
        economy.campTile = safe
        tiles[safe].vegetation = max(64, tiles[safe].vegetation)
        tiles[safe].crater = 0
        tiles[safe].site = .home
        tiles[safe+1].site = .landmark
        let count = 4 + dice.pick(5)
        for _ in 0..<count { addResident(near: safe) }
        food = count*3
        // Give the child a clear sightline on the eastern edge of the camp.
        // A small household may not have generated a child by chance.
        if !satellites.isEmpty, let i = people.firstIndex(where: \.child) ?? people.indices.last {
            people[i].child = true
            people[i].family = Household(i,child:true)
            people[i].habit = "会替星星取名"
            people[i].job = .observe
            people[i].x = Self.center(safe) + 0.032
            people[i].target = people[i].x
            people[i].facingRight = true
            people[i].lockUntil = tick + 120
            people[i].lastEvent = "给上一纪的卫星取名「不落星」。"
        }
        callDog()
        let firstLight = satellites.isEmpty ? "河岸重生" : "第二次仰望"
        let key = record(.rebirth,"第 \(epoch) 纪 · "+firstLight,
                         "\(count) 位牧人循着草色来到"+tiles[safe].name+"。他们带来了"+homeland.locality+"的手艺。",
                         at:safe,cause:state.source,capture:true)
        tellTales(cause: key)
        if let relic {
            let story = relic.story ?? 0
            let clue = story > 0 ? Legend.book[story].legacy : "第 \(old) 纪留下的" + relic.name + "，给工匠带来一条线索。"
            let event = record(.discovery, "在草丛里找到" + relic.name, clue, at:relic.tile,cause:state.source)
            remember(relic,event:event)
        }
        if let first = satellites.first {
            record(.discovery, "他们叫它「不落星」", "一个孩子指向第 \(first) 纪留下的卫星。那颗星还在闪。", at: safe, cause: state.source, capture:true, ceremony:.firstStar)
        }
    }
}
