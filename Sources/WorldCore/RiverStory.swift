import Foundation

/// An index into evidence already in the journal. A play can be incomplete.
/// No rain, lightning, launch or response is invented to fill a missing beat.
public enum RiverAct: Int, Identifiable, CaseIterable, Sendable {
    case rain, lightning, stars
    public var id: Self { self }
    public var name: String {
        switch self { case .rain: "第一场雨"; case .lightning: "第一束电"; case .stars: "第二次仰望" }
    }
    public var mark: Keepsake {
        switch self { case .rain: .blueThread; case .lightning: .lantern; case .stars: .chart }
    }
    public var symbol: String {
        switch self { case .rain: "cloud.rain"; case .lightning: "bolt"; case .stars: "sparkles" }
    }
}

public struct RiverStory: Sendable {
    public struct Page: Sendable, Identifiable {
        public let entry: Entry
        public let heading: String
        public var id: Int { entry.id }

        /// Times are shared by the interactive player and the exported film.
        public var duration: Double {
            if entry.kind == .extinction { return 13.375 }
            if entry.kind == .launch { return 5.5 }
            if entry.meeting != nil { return 9.75 }
            if entry.ceremony == .ribbon { return entry.cast == nil ? 6.25 : 8.5 }
            if entry.ceremony == .firstStar || entry.ceremony == .reception { return 6.25 }
            if entry.ceremony == .grid { return 6 }
            return entry.text.count > 39 ? 6.5 : 5
        }
    }

    public let act: RiverAct
    public let pages: [Page]
    public let note: String
    public let tile: Int
    public var span: String {
        guard let start = pages.first?.entry.epoch,let end = pages.last?.entry.epoch else { return "还未开篇" }
        return end == start ? "第 \(start) 纪" : "第 \(start) 纪至第 \(end) 纪"
    }
    public var duration: Double { pages.reduce(0) { $0+$1.duration } }

    public init(_ act: RiverAct, in world: World, epoch: Int? = nil) {
        self.act = act
        let rows = world.journal
        var parts = [Page]()
        func include(_ item: Entry?,_ caption: String) {
            guard let item,!parts.contains(where:{ $0.id == item.id }) else { return }
            parts.append(Page(entry:item,heading:caption))
        }
        switch act {
        case .rain:
            // A river keeps the most recent opening touched by a player,
            // even during the first quiet days of the next civilisation.
            let touched = rows.last { ($0.kind == .route && $0.cause != nil) || ($0.cast?.spell == .rain && $0.era == .camp) }
            let age = epoch ?? touched?.epoch ?? world.epoch
            let then = rows.filter { $0.epoch == age }
            let origin = then.first { $0.kind == .origin || $0.kind == .rebirth }
            let route = then.first { $0.kind == .route }
            let shower = then.first { $0.id == route?.cause && $0.cast?.spell == .rain }
                ?? then.first { $0.cast?.spell == .rain && $0.era == .camp }
            let ribbon = then.first { $0.ceremony == .ribbon && $0.kind == .festival }
            let trade = then.first { $0.kind == .settlement && $0.cause != nil }
            include(origin,age == 1 ? "借宿一晚" : "草色里的来客")
            include(shower,shower?.ceremony == .ribbon ? "树上的第一片红布" : "河湾接住了雨")
            include(route,route?.title ?? "")
            include(then.first { $0.kind == .era && $0.era == .village },"有了落脚的地方")
            include(then.first { $0.naming == .water },"雨给树取了名")
            if let trade,let arrival = then.first(where:{ $0.id == trade.cause && $0.cast?.spell == .rain }) {
                include(arrival,"另一岸的来客")
                include(trade,"第一次赶集")
            }
            include(ribbon,"又是一年春雨")
            if let route,let shower,route.cause == shower.id {
                let place = world.name(at:shower)
                note = "第 \(shower.day) 日，雨落在" + place + "。第 \(route.day) 日，" +
                    (route.route == .pasture ? "牧人追着新草出发，选了四季换牧。" : "大家顺着湿土修渠，选了沿河耕作。")
            } else if age == world.epoch && world.route == .undecided && world.disaster == nil {
                note = "在牧场或蓝麦田落一场雨。等到第三天，再回来看看大家决定往哪儿走。"
            } else if let route {
                note = "第 \(route.day) 日，大家选了" + route.title + "。没有记下影响这次决定的雨。"
            } else if age == world.epoch && world.disaster != nil {
                note = "让草木先回来，新来的牧人才会决定在哪里过夜。"
            } else {
                note = "这一纪没有留下选择定居路线的记录。"
            }
            tile = shower?.tile ?? route?.tile ?? 3

        case .lightning:
            let latest = rows.last { $0.cast?.spell == .bolt || $0.project == .conductors || $0.ceremony == .grid }
            let age = epoch ?? latest?.epoch ?? world.epoch
            let then = rows.filter { $0.epoch == age }
            let study = then.first { $0.project == .conductors }
            let strike = then.first { $0.cast?.spell == .bolt }
            let learnedFrom = then.first { $0.id == study?.cause && $0.cast?.spell == .bolt }
            let hill = then.first { $0.naming == .light }
            let grid = then.first { $0.ceremony == .grid && $0.era >= .electric } ?? then.first { $0.ceremony == .grid }
            include(strike,"云下的第一束电")
            if learnedFrom?.day != strike?.day || learnedFrom?.tile != strike?.tile {
                include(learnedFrom,"工匠记下落点")
            }
            include(hill,"人们叫它雷丘")
            include(study,"让闪电沿着铜线走")
            include(then.first { $0.placeCustom == .light && $0.ceremony == .custom },"雷丘的点灯夜")
            if grid != nil { include(then.first { $0.kind == .era && $0.era == .electric },"接通城市电网") }
            include(grid,"灯从西边亮起")
            if let grid,let study {
                note = "第 \(study.day) 日学会防雷。第 \(grid.day) 日，" + world.name(at:grid) + "的雷光点亮了街灯。"
            } else if study != nil {
                note = "工匠已经架起导体。再落一束电，或等城市遇到雷雨，看看街灯。"
            } else if strike != nil {
                note = "第一次雷击已经记下。再试一次，工匠会把防雷和储电提前。"
            } else {
                // A late natural festival cannot by itself prove a hit.
                parts.removeAll()
                note = "点一次落雷，留下第一束电。多在同一处落雷，那里也许会有自己的名字。"
            }
            tile = hill?.tile ?? learnedFrom?.tile ?? strike?.tile ?? World.stationTile

        case .stars:
            let launch = rows.first { $0.kind == .launch }
            if let launch {
                let end = rows.first { $0.kind == .extinction && $0.id > launch.id }
                let later = rows.filter { $0.epoch > launch.epoch }
                let firstStar = later.first { $0.ceremony == .firstStar }
                let answer = later.first { $0.kind == .signal && ($0.cause == launch.id || $0.cause == nil) }
                let decoded = later.first { $0.meeting == .star }
                include(launch,"把问候留在天上")
                include(end,"灯火熄灭")
                if let end {
                    include(later.first { $0.kind == .rebirth && $0.cause == end.id },"有人沿着新草来")
                    include(later.first { $0.kind == .discovery && $0.ceremony == nil && $0.cause == end.id },"瓦砾中的礼物")
                }
                include(firstStar,"他们叫它不落星")
                include(answer,"山谷的回声")
                include(decoded,"旧信号里的故乡")
                if let answer {
                    note = "第 \(launch.epoch) 纪送上天的" + (answer.changed == true ? "风声" : "羊铃声") +
                        "，在第 \(answer.epoch) 纪第 \(answer.day) 日有了回音。"
                } else if firstStar != nil {
                    note = "孩子已经给它起了名字。等人们重新接通电网，旧世界的问候才会传到地面。"
                } else if end != nil {
                    note = "地面安静了，天上的星还在。留一点时间给草和飞鸟。"
                } else {
                    note = "卫星已经入轨。若有一天旧城成了遗迹，下一纪的人也能看见它。"
                }
            } else {
                note = "等文明造好第一枚火箭。卫星升空的时候，这一幕才会开始。"
            }
            tile = World.launchTile
        }
        pages = parts.sorted { $0.id < $1.id }
    }
}
