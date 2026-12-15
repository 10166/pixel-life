import Foundation

public enum StudyStatus: String, Sendable {
    case learned = "已掌握"
    case inProgress = "研究中"
    case available = "可研究"
    case waiting = "等候中"
    case future = "尚未抵达"
    case suspended = "修整中"
}

extension Technology {
    public func label(in world: World) -> String {
        switch (self, world.route) {
        case (.tending,.fields): "农时历"
        case (.tending,.pasture): "换牧历"
        case (.stores,.pasture): "草料集散棚"
        case (.wheel,.pasture): "换牧车队"
        case (.wheel,.fields): "水车与渡船"
        default: name
        }
    }

    public func use(in world: World) -> String {
        switch self {
        case .tending where world.route == .fields: "记录播种时节，沿河开出第一道渠"
        case .tending where world.route == .pasture: "看草色迁营，把毡房搭在下一片草场"
        case .stores where world.route == .pasture: "收好越冬草料，用羊毛向车队换口粮"
        case .wheel where world.route == .pasture: "驮着羊毛和干草，沿盐路交换物资"
        case .wheel where world.route == .fields: "水车提水，渡娘把麦种送到河对岸"
        case .astronomy where world.satellites.isEmpty: "测量星辰的位置，绘制第一张星图"
        case .payload where world.alternateBell: "把这片麦田里的风声送入轨道"
        default: effect
        }
    }

    public func place(in world: World) -> Int {
        switch self {
        case .knots: world.economy.campTile
        case .tending: world.route == .pasture ? 2 : 8
        case .stores, .press: 12
        case .wheel: 5
        case .script, .engine, .catenary, .electricity: World.stationTile
        case .roads: World.fordTile
        case .smelting, .computation, .collaboration: 17
        case .schools: 13
        case .astronomy: 20
        case .payload: World.launchTile
        case .conductors: world.conductorTile
        }
    }
}

extension World {
    public var shepherdName: String { people.first { $0.skill == .sheep }?.name ?? "牧人" }
    public var listener: Resident? {
        let craft: Job = firstSignalWind == true ? .food : .sheep
        return people.first { $0.skill == craft } ?? people.first
    }
    public var farmerName: String { people.first { $0.skill == .food }?.name ?? "农人" }

    public func state(of project: Technology) -> StudyStatus {
        if economy.known.contains(project) { return .learned }
        if disaster != nil { return .suspended }
        if economy.studying == project { return .inProgress }
        if project.era > era { return .future }
        if project == .conductors && economy.strikeCount < 2 { return .waiting }
        return project.prerequisites.allSatisfy(economy.known.contains) ? .available : .waiting
    }

    /// This is the same readiness condition used by the daily settlement.
    /// Waiting for a harvest can be meaningful even with a full progress bar.
    func practicalRequirement(_ project: Technology) -> String? {
        if project == .tending {
            if route == .undecided { return "连续两次观察河水和牧草，再决定去向。" }
            if route == .pasture && economy.migrations < 2 { return "等牧人完成第二次迁营。" }
            if route == .fields && economy.harvests < 2 { return "等田野迎来第二次收成。" }
        }
        if project == .roads && !economy.cityState { return "聚落需要十二位居民、仓储和车轮，才能连成城邦。" }
        return nil
    }

    public func report(on project: Technology) -> String {
        switch state(of:project) {
        case .learned:
            if let event = discovery(of:project) { return "第 \(event.epoch) 纪第 \(event.day) 日，苇湾学会了这门手艺。" }
            return "这门手艺已在河湾传开。"
        case .suspended: return "工坊正在等草木复绿。下一纪会从头学习。"
        case .future: return "要等到" + project.era.title(for:route) + "，工匠才有合适的工具。"
        case .available:
            if let task = economy.studying { return "工匠正忙着研究" + task.label(in:self) + "。一次只推进一项研究。" }
            return "已有足够的知识，等待工坊安排人手。"
        case .waiting:
            if project == .conductors && economy.strikeCount < 2 {
                return "记录到 \(economy.strikeCount) 次雷击。两次雷击后，工匠会优先考虑如何引开雷光。"
            }
            let missing = project.prerequisites.filter { !economy.known.contains($0) }
            return "还需要先掌握" + missing.map { $0.label(in:self) }.joined(separator:"和") + "。"
        case .inProgress:
            if food < people.count*2 { return "先补足两天口粮，居民会回来继续研究。" }
            if let missing = practicalRequirement(project) { return missing }
            let work = max(0, project.cost-economy.research)
            if economy.research == 0 && economy.workers > 0 && !economy.known.isEmpty {
                return "刚接下这份活。下一日开始投入工时。"
            }
            if economy.workers == 0 { return "正在分配人手。留足口粮、修好房屋之后，工匠才会开工。" }
            return "上一个模拟日投入 \(economy.workers) 份工时，还差 \(work) 份。"
        }
    }

    public func clue(for project: Technology) -> String {
        if disaster != nil { return "复绿以后，下一代会在旧土地上重新学习手艺。" }
        switch project {
        case .tending, .knots:
            if route == .undecided { return "让雨落在西边草坡或渡口下游，会影响他们定居的地方。" }
            if let id = economy.latestRain, let rain = journal.last(where: { $0.id == id }) {
                return "第 \(rain.day) 日的雨落在\(tiles[rain.tile].name)。居民选了\(route.rawValue)。"
            }
            return route == .fields ? "湿润的土壤让居民选择了耕作。" : "丰茂的牧草让居民选择了换牧。"
        case .conductors:
            if economy.protected { return "如今再有雷电，留意导体和地面上次第亮起的灯。" }
            return "给河面引雷也能留下记录，水面不会着火。"
        case .stores:
            return "储粮上限由七日增至十二日。留足口粮和空床，就有人来定居。"
        case .wheel:
            return route == .pasture ? "每六日一次的交易能腾出人手帮忙研究。" : "在渡口找找提水的木轮和上下移动的水桶。"
        case .script: return "集市旁的布告牌上，木笔写下新的收成。"
        case .roads: return "驿路沿着河岸铺开。多年以后的站台还会建在这里。"
        case .smelting: return "在工匠街的炉口，火星随着鼓风一阵阵升起。"
        case .press: return "压板落下，带着墨迹的纸会从台下滑出来。"
        case .engine: return "留意北门的拱顶车站和拖着分节客车的机车。"
        case .electricity:
            return satellites.contains(where: { $0 < epoch }) ? "旧卫星还在天上。接通电网后，这里能听见前一纪的声音。" :
                "电杆上架起了绝缘子，线路沿盐路延伸。"
        case .schools: return "孩子们围在黑板前，跟着先生习字。"
        case .catenary: return "高架桥把轨道抬到街道上方，宽檐车站取代了老站。"
        case .astronomy:
            return satellites.contains(where: { $0 < epoch }) ? "追踪旧卫星让天文测量每天多推进两份工时。" :
                "天黑后去东边看看，望远镜正在缓慢转向。"
        case .computation: return "机柜一列列亮起，闪烁的灯记录着每一次运算。"
        case .collaboration: return "自动运输车把各个工坊的部件运到发射场。"
        case .payload:
            return hasLaunched ? "每次卫星过境，都可能捎回明天的天气。" : "发射塔旁六段灯依次亮起，就快准备好了。"
        }
    }

    public func discovery(of project: Technology) -> Entry? {
        journal.last { e in
            guard e.epoch == epoch && e.kind == .research else { return false }
            return e.project == project || (e.project == nil && e.title == "学会了"+project.name)
        }
    }
}
