import Foundation

public enum Technology: Int, Codable, Sendable, CaseIterable, Identifiable {
    case knots, tending, stores, wheel, script, roads, smelting, press, engine
    case electricity, schools, catenary, astronomy, computation, collaboration, payload
    case conductors

    public var id: Int { rawValue }
    public var name: String {
        ["结绳记事", "季候历", "公共粮仓", "车轮与渡船", "文字", "驿路与石桥",
         "冶炼", "活字印刷", "蒸汽动力", "城市电网", "公共教育", "轨道电气化",
         "天文测量", "计算机", "协作装配", "卫星与运载器", "防雷与储电"][rawValue]
    }
    public var effect: String {
        ["用绳结记录羊群和食物", "循着水草和雨季安排下一次迁徙或播种",
         "多留几日余粮，村外也能安家", "用车队和木船把货送到对岸",
         "把收成与河水涨落存进书里", "连通河湾两岸，驿骑开始传信",
         "工匠能锻造耐用的轮轴", "学徒也有了自己的工艺手册",
         "机车、锯齿厂房和铁桥沿盐路生长", "城里第一次用同一张电网",
         "学校让更多人参与研究", "高铁与高架站一同落成",
         "测定旧星的轨道", "算出可靠的发射窗口", "装配厅和发射场开始合造一枚火箭",
         "向未来的居民送去两声问候", "雷光被引到导体，街灯依次亮起"][rawValue]
    }
    public var cost: Int {
        [3, 4, 20, 33, 44, 55, 105, 113, 205, 226, 243, 305, 340, 415, 468, 660, 8][rawValue]
    }
    public var era: Era {
        switch self {
        case .knots, .tending, .conductors: .camp
        case .stores, .wheel, .script, .roads: .village
        case .smelting, .press, .engine: .kingdom
        case .electricity, .schools, .catenary: .steam
        case .astronomy, .computation, .collaboration: .electric
        case .payload: .orbital
        }
    }
    public var prerequisites: [Self] {
        switch self {
        case .knots: []
        case .conductors, .tending: [.knots]
        case .stores, .wheel: [.tending]
        case .script: [.stores]
        case .roads: [.wheel, .script]
        case .smelting, .press: [.roads]
        case .engine: [.smelting, .press]
        case .electricity, .schools: [.engine]
        case .catenary: [.electricity, .schools]
        case .astronomy, .computation: [.catenary]
        case .collaboration: [.astronomy, .computation]
        case .payload: [.collaboration]
        }
    }
    public var opens: Era? {
        switch self {
        case .tending: .village
        case .roads: .kingdom
        case .engine: .steam
        case .catenary: .electric
        case .collaboration: .orbital
        default: nil
        }
    }
}

public struct Economy: Sendable, Codable, Equatable {
    public internal(set) var beds = 8
    public internal(set) var wood = 3
    public internal(set) var daysFed = 0
    public internal(set) var harvests = 0
    public internal(set) var migrations = 0
    public internal(set) var shortDays = 0
    public internal(set) var idleDays = 0
    public internal(set) var farmVotes = 0
    public internal(set) var flockVotes = 0
    public internal(set) var cityState = false
    public internal(set) var research = 0
    public internal(set) var studying: Technology? = .knots
    public internal(set) var known: [Technology] = []
    public internal(set) var relearning: [Technology]?
    public var rebuilding: Bool { studying.map { relearning?.contains($0) == true } ?? false }
    public internal(set) var workers = 0
    public internal(set) var yield = 0
    public internal(set) var strikeCount = 0
    public internal(set) var campTile = 7
    public internal(set) var hazardIDs: [Int] = []
    public internal(set) var latestRain: Int?
    public internal(set) var launchedAtDay: Int?
    public internal(set) var ribbonCause: Int?
    public internal(set) var springObserved: Int?
    public internal(set) var gridSeason: Int?
    public internal(set) var forecastSeason: Int?
    public internal(set) var market: Market?
    public internal(set) var chorus: UInt8?
    public var progress: Double {
        guard let studying else { return 1 }
        return min(1, Double(research) / Double(studying.cost))
    }
    public var protected: Bool { known.contains(.conductors) }
}

extension World {
    public var title: String {
        if disaster != nil { return "废墟复绿" }
        if era == .village && economy.cityState { return "河湾城邦" }
        return era.title(for:route)
    }
    public var conductorTile: Int {
        tiles.first { $0.memory == "雷丘" && !$0.ground.water }?.id ?? 16
    }
    public var need: String {
        if let disaster { return disaster.age < 150 ? "雨水能让焦土更早萌芽" : "等草木和鸟群带回新的牧人" }
        if let warningMessage { return warningMessage }
        if food < people.count * 2 { return "先留足两天口粮，居民正在采集" }
        if economy.rebuilding, let tech = economy.studying { return "依照旧手稿重建"+tech.label(in:self)+"，研究速度为平时的三倍" }
        if route == .undecided { return "连续两次观察河水与牧草，再决定去向" }
        if economy.studying == .roads && people.count < 12 { return "第二处聚落需要十二位居民" }
        if launchReady { return "发射场已就绪，等待倒计时" }
        if hasLaunched, let prediction { return "卫星捎来消息，明日河湾" + prediction.description }
        if hasLaunched { return "卫星过境时，仔细听那两声问候" }
        if let project = economy.studying {
            if let pending = practicalRequirement(project) { return pending }
            return "还需 \(max(0, project.cost - economy.research)) 份工时，" + project.use(in:self)
        }
        return "工坊正在修整"
    }

    mutating func chooseProject() {
        let known = economy.known
        let early = economy.strikeCount >= 2 && !known.contains(.conductors)
        let candidates = Technology.allCases.filter { tech in
            !known.contains(tech) && tech.era <= era && tech.prerequisites.allSatisfy(known.contains)
                && (tech != .conductors || early)
        }
        func rank(_ tech: Technology) -> Int {
            if tech == .conductors { return 120 }
            if tech == .stores && food < people.count*4 { return 100 }
            if tech == .wheel && route == .pasture { return 90 }
            if tech == .astronomy && !satellites.isEmpty { return 82 }
            if tech == .schools && economy.hazardIDs.count == 3 { return 80 }
            return 50 - tech.id
        }
        economy.studying = candidates.max { rank($0) < rank($1) }
        economy.research = 0
    }

    mutating func chooseRoute() {
        guard route == .undecided else { return }
        let wet = tiles[8].moisture + tiles[7].fertility/2 + economy.farmVotes * 5
        let grass = tiles[2].vegetation + tiles[1].fertility/2 + economy.flockVotes * 5
        if wet >= grass { economy.farmVotes += 1 }
        else { economy.flockVotes += 1 }
        guard max(economy.farmVotes, economy.flockVotes) >= 2, day >= 3 else { return }
        route = economy.farmVotes > economy.flockVotes ? .fields : .pasture
        let place = route == .fields ? 8 : 2
        let helpfulRain = journal.last { e in
            guard e.epoch == epoch, e.cast?.spell == .rain else { return false }
            return route == .fields ? (5...9).contains(e.tile) : e.tile < 5
        }
        economy.latestRain = helpfulRain?.id
        let why = helpfulRain.map {
            "那场落在" + tiles[$0.tile].name + "的雨改变了去处。"
        } ?? ""
        let sentence = route == .fields ? farmerName + "在渡口下游找到湿土，沿河挖出第一道水渠。" :
            shepherdName + "跟着吃饱的羊走向西风口，大家约好四季换牧。"
        record(.route, route.rawValue, why + sentence, at: place, cause: economy.latestRain, capture: true)
    }

    mutating func settleDay() {
        let n = people.count
        guard n > 0 else { return }
        chooseRoute()
        if era == .camp && route == .fields && economy.harvests < 2 && day >= 6 &&
           (tiles[8].moisture > 92 || tiles[8].moisture < 30) {
            let flooded = tiles[8].moisture > 92
            tiles[8].moisture = 65
            record(.rescue, flooded ? "河岸开了一条排水沟" : "从河湾提水",
                   flooded ? "水从田里退去，浸湿的麦子又能抽芽了。" : farmerName + "和孩子们接力浇水，保住了下一次收成。",at:8)
        }
        if localLegend == 7 && weather == .snow { alternateLegend = true }
        let fertile = route == .pasture ? tiles[2] : tiles[8]
        let harvest = fertile.moisture >= 30 && fertile.moisture <= 92 && fertile.vegetation >= 15
        let shortage = food < 2*n
        let fireCount = tiles.reduce(0) { $0 + ($1.fire > 0 ? 1 : 0) }
        let efficiency = (era >= .kingdom || economy.known.contains(.stores)) ? 3 : 2
        let growers = min(n, max(4, (n + efficiency - 1) / efficiency + (shortage ? 2 : 1)))
        let boost = (harvest && route != .undecided ? 2 : 0) + (route == .pasture && flock.count >= 4 ? 1 : 0)
        let loss = min(growers, fireCount + (weather == .storm && era < .electric ? 1 : 0))
        economy.yield = growers * efficiency + boost - loss
        food = min(n * (economy.known.contains(.stores) ? 12 : 7), max(0, food - n + economy.yield))
        if food < n { economy.shortDays += 1 }
        if food > 4*n && economy.beds > n { economy.daysFed += 1 } else { economy.daysFed = 0 }
        if food > n*2 {
            if harvest && route == .fields { economy.harvests += 1 }
            if route == .pasture && day % 2 == 1 {
                economy.migrations += 1
                if era <= .village && day <= 18 { moveCamp() }
            }
        }
        if day.isMultiple(of: 5) && flock.count < (route == .pasture || economy.market?.open == true ? 8 : 4) {
            flock.append(Sheep(id: flock.count, x: flock.first?.x ?? 0.15))
        }
        var available = max(0, n - growers - min(2, fireCount))
        if available > 0 && n >= economy.beds - 1 && economy.beds < 48 {
            economy.wood += 2
            available -= 1
            if economy.wood >= 4 { economy.wood -= 4; economy.beds += 4 }
        }
        if economy.daysFed >= 2 && n < min(48,economy.beds) {
            economy.daysFed = 0
            addResident()
        }
        if era == .village && !economy.cityState && people.count >= 12 &&
            economy.known.contains(.stores) && economy.known.contains(.wheel) {
            economy.cityState = true
            tiles[13].site = .home
            record(.settlement, "河湾有了集市", "车夫与仓管在北门交换第一批粮袋，河湾连成城邦。", at: 14, capture: true)
        }
        let delivery = tradeDay(available:&available)
        if delivery {
            economy.yield += 2
            food = min(people.count*(economy.known.contains(.stores) ? 12 : 7),food+2)
        }
        if economy.studying == nil { chooseProject() }
        economy.workers = min(available, [2,3,6,9,12,14][era.rawValue])
        if food >= 2*n && economy.workers > 0, let tech = economy.studying {
            economy.idleDays = 0
            // A wet harvest can free a farmer. An exchange caravan brings an extra craftsperson.
            // Storm repairs cost real labour, but leave one apprentice on the project.
            if era > .camp {
                let fieldDay = route == .fields && harvest && weather == .rain
                let trading = route == .pasture && day % 6 == 0
                if (fieldDay || trading) && available > economy.workers { economy.workers += 1 }
                if weather == .storm && !economy.protected { economy.workers = max(1, economy.workers - 2) }
                if weather == .snow && era <= .kingdom { economy.workers = max(1, economy.workers - 1) }
                if tech == .astronomy && !satellites.isEmpty { economy.workers += 2 }
                if delivery && available > economy.workers { economy.workers += 1 }
            }
            economy.research += economy.workers * (economy.rebuilding ? 3 : 1)
            if relic != nil && era < .steam && day % 4 == 0 { economy.research += 1 }
            let ready = practicalRequirement(tech) == nil
            if ready && economy.research >= tech.cost && threat == nil {
                finish(tech)
            }
        } else if !hasLaunched && !launchReady {
            economy.idleDays += 1
            if economy.idleDays >= 3 {
                food = max(food, people.count * 5)
                economy.beds = max(economy.beds, people.count+1)
                economy.idleDays = 0
                tiles[8].vegetation = 64
                tiles[8].moisture = 62
                record(.rescue, "渡口来了旅行队", "连续三日没有余力，旅行队带来种子和晒干的鱼。", at: 7)
            }
        }
        if day % 96 == 5 && !launchReady && weather != .storm { gatherAtHome() }
        celebratePlace()
        meetingToday()
    }

    mutating func finish(_ tech: Technology) {
        let restored = economy.relearning?.contains(tech) == true
        economy.relearning?.removeAll { $0 == tech }
        if economy.relearning?.isEmpty == true { economy.relearning = nil }
        economy.known.append(tech)
        let effect = tech.use(in:self) + "。"
        let cause: Int?
        switch tech {
        case .conductors: cause = journal.last { $0.epoch == epoch && $0.cast?.spell == .bolt }?.id
        case .tending: cause = journal.last { $0.epoch == epoch && $0.kind == .route }?.id
        case .roads: cause = journal.last { $0.epoch == epoch && $0.kind == .settlement }?.id
        case .astronomy where !satellites.isEmpty:
            cause = journal.last { $0.epoch == epoch && $0.ceremony == .firstStar }?.id
        default: cause = journal.last { e in
            e.epoch == epoch && e.project.map(tech.prerequisites.contains) == true
        }?.id
        }
        let key = record(.research,(restored ? "找回了" : "学会了") + tech.label(in:self),effect,at:tech.place(in:self),
                         cause:cause,capture:true,project:tech)
        if let next = tech.opens {
            era = next
            buildDistricts()
            let event = record(.era, "进入" + title, effect, at: 14, cause: key, capture: true)
            tellTales(cause: event)
        }
        if tech == .payload { launchReady = true }
        if tech == .astronomy { decodeOldSignal() }
        if tech == .electricity && satellites.contains(where: { $0 < epoch }) {
            let wind = firstSignalWind == true
            let name = listener?.name ?? "守夜人"
            let text = wind ? "接收机里传来旧麦田的风声。" + name + "抬起头，窗外却没有一片叶子在动。" :
                "接收机里传来旧世界的羊铃。" + name + "说，羊圈里也有这样的声音。"
            if let id = listener?.id { people[id].lastEvent = text }
            let first = journal.first { $0.kind == .launch && $0.epoch == satellites.first }?.id
            record(.signal,wind ? "从前的风" : "山谷回答了两声",text,at:World.launchTile,cause:first,capture:true,changed:wind,ceremony:.reception)
        }
        chooseProject()
    }

    public mutating func launch() {
        guard listening == nil, disaster == nil, launchReady, !hasLaunched, era == .orbital else { return }
        launchReady = false
        hasLaunched = true
        if satellites.isEmpty { firstSignalWind = alternateBell }
        let again = satellites.last == epoch
        if !again { satellites.append(epoch) }
        economy.launchedAtDay = day
        if crisis?.omen == nil { crisis?.reset(orbit:true) }
        let key = record(.launch, again ? "重新接通轨道" : "第一颗卫星升空",
                         again ? "新探测器追上了旧卫星，那两声问候又回到了河湾。" : "苇湾在轨道上点起一盏不会熄灭的灯。", at: Self.launchTile,
                         cause:discovery(of:.payload)?.id,capture:true)
        tellTales(cause: key)
    }

    mutating func moveCamp() {
        let previous = economy.campTile
        let next = previous == 2 ? (era == .camp ? 7 : 11) : 2
        if era == .camp || previous != 11 { tiles[previous].site = nil }
        if era == .camp {
            tiles[previous+1].site = nil
            tiles[next+1].site = .landmark
        }
        economy.campTile = next
        tiles[next].site = .home
        for i in people.indices where people[i].skill == .sheep || people[i].child {
            people[i].home = next
            people[i].target = Self.center(next)
        }
    }
}
