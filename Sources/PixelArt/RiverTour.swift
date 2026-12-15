import Foundation
import WorldCore

/// Live shots have no effects on the simulation. The tour only reads the same
/// presentation snapshot that the ground strip uses. It is safe to interrupt.
public struct RiverShot: Sendable, Equatable {
    public enum Subject: Sendable, Equatable {
        case scene, lead, dog, station, launch, impact, newAge, heritage, firstStar
    }
    public let subject: Subject
    public let tile: Int
    public let title: String
    public let caption: String
    public let event: Int?
    init(_ tile: Int, _ title: String, _ caption: String, _ subject: Subject = .scene, event: Int? = nil) {
        self.tile = tile
        self.title = title
        self.caption = caption
        self.subject = subject
        self.event = event
    }

    public func center(in positions: StreetLayout) -> Double {
        let x: Int? = switch subject {
        case .lead: positions.flock.first
        case .dog: positions.dog
        case .firstStar: Int((World.center(tile)+0.032)*Double(positions.width))+7
        default: nil
        }
        if let x { return Double(x)/Double(positions.width) }
        return World.center(tile)
    }
}

public struct RiverTour: Sendable {
    public private(set) var shot: RiverShot?
    public private(set) var began = 0.0
    public private(set) var changes = 0
    private var deadline = 0.0
    private var lastStation = -60.0
    private var lastStory = -60.0
    private var lastCeremony = -60.0
    private var lastID = 0
    private var lastEra: Era?
    private var epoch = 0
    private var cursor = 0
    private var aftermath = -1

    public init() {}

    private mutating func cut(_ shot: RiverShot, _ now: Double, duration: Double = 12) {
        self.shot = shot
        began = now
        deadline = now + duration
        changes += 1
    }

    /// Real-time pacing gives the audience time to read even at 96×.
    /// A missed ceremony is still available through its chronicle entry.
    public mutating func observe(_ w: World, _ scene: SceneInput, skip: Bool = false, paused: Bool = false) {
        let now = scene.time
        let first = shot == nil
        let newAge = lastEra != nil && lastEra != w.era
        let reborn = epoch != 0 && w.epoch != epoch
        let changed = lastID != w.nextID
        let age = now-began
        defer { lastID = w.nextID; lastEra = w.era; epoch = w.epoch }

        if let ruins = w.disaster {
            let phase = ruins.age < 120 ? 0 : ruins.age < 450 ? 1 : 2
            if phase != aftermath || skip {
                aftermath = phase
                let relic = w.relic
                switch phase {
                case 0:
                    let title = ruins.calamity?.rawValue ?? "星落"
                    let story = ruins.calamity?.scar ?? "屋顶一座座暗了下来，震动沿着河岸传向两头。"
                    cut(RiverShot(ruins.origin,title,story,.impact,event:ruins.source),now)
                case 1:
                    let name = relic?.name ?? "旧物"
                    cut(RiverShot(relic?.tile ?? ruins.origin,"灰烬里的" + name,
                                  "石缝里长出新芽。等有人经过，也许能认出上一纪留下的" + name + "。",.heritage,event:ruins.source),now)
                default:
                    cut(RiverShot(3,"羊群回来了","先是鸟，接着是羊。河口的草地又能供养一户人家了。",.lead,event:ruins.source),now)
                }
            }
            return
        }
        if reborn || aftermath >= 0 {
            aftermath = -1
            cursor = 0
            let sight = w.journal.last { $0.epoch == w.epoch && $0.ceremony == .firstStar } ??
                w.journal.last { $0.epoch == w.epoch && $0.kind == .rebirth }
            if let e = sight {
                cut(RiverShot(e.tile,e.title,e.text,e.ceremony == .firstStar ? .firstStar : .scene,event:e.id),now,duration:7.6)
                return
            }
        }
        if changed && !first, let e = w.journal.last(where:{ $0.id > lastID && $0.kind == .launch }) {
            cut(RiverShot(World.launchTile,e.title,e.text,.launch,event:e.id),now,duration:8.0)
            return
        }
        if changed && !first, let e = w.journal.last(where: {
            $0.id > lastID && $0.calamity != nil && ($0.kind == .crisis || $0.kind == .rescue)
        }) {
            cursor = 0
            cut(RiverShot(e.tile,e.title,e.text,.scene,event:e.id),now,duration:9)
            return
        }
        if newAge {
            cursor = 0
            lastStation = now - 60
            let e = w.journal.last { $0.epoch == w.epoch && $0.kind == .era }
            let target = w.era == .village ? 12 : World.stationTile
            let mention = e?.text ?? w.need
            cut(RiverShot(target,"走进" + w.title,mention,.newAge,event:e?.id),now,duration:8)
            return
        }
        if paused && !first && !skip { return }
        if !skip {
            // Keep the launch in frame through wing deployment. A fair or
            // forecast logged at the same moment stays in the journal.
            // The rebirth creates a .firstStar entry on the very same
            // frame. Do not replace its two-person composition with a
            // generic cut to the camp centre on the next frame.
            if now < deadline && (shot?.subject == .launch || shot?.subject == .firstStar) { return }
            if let moment = scene.meeting, moment.active, moment.age < 1.75, now-lastCeremony > 2,
               let event = w.encounter(moment.scene), event.epoch == w.epoch {
                lastCeremony = now
                cut(RiverShot(event.tile,event.title,event.text,event:event.id),now,duration:MeetingFrame.duration)
                return
            }
            if let frame = scene.ceremony, frame.active, frame.age < 1.75, now-lastCeremony > 2,
               let e = w.journal.last(where:{
                   $0.epoch == w.epoch && $0.ceremony == frame.event &&
                   (frame.event != .custom || $0.tile == frame.tile)
               }) {
                lastCeremony = now
                let place = frame.event == .ribbon ? 3 : e.tile
                cut(RiverShot(place,e.title,e.text,frame.event == .firstStar ? .firstStar : .scene,event:e.id),now,duration:8.1)
                return
            }
            if changed && !first,
               let e = w.journal.last(where:{ $0.id > lastID && ($0.kind == .route || $0.ceremony == .grid) }) {
                cut(RiverShot(e.tile,e.title,e.text,event:e.id),now,duration:10)
                return
            }
            if now < deadline && shot?.subject == .station { return }
            // Leave a reading interval before the approach so that a 12-second
            // sightseeing cut cannot land in the middle of the first boarding.
            if let rail = Rail(era:w.era), now-lastStation > 48,
               scene.renewal == nil, let clock = scene.trainTime {
                let arrival = rail.stationArrival - clock.truncatingRemainder(dividingBy:rail.period)
                if (0.8...4.2).contains(arrival) && (first || age > 3.7) && scene.ceremony == nil {
                    lastStation = now
                    let e = w.journal.last { $0.story == 0 && $0.epoch == w.epoch && $0.era == w.era }
                    let note = ["汽笛响过，行李员要把邮包交给下一站的人。",
                                "等车门和站台对齐，换乘的旅客就能下车了。",
                                "等悬浮舱停稳，站台上的接驳桥就会伸出去。"][w.era.rawValue-3]
                    cut(RiverShot(World.stationTile,w.era.vehicle + "进站",note,.station,event:e?.id),
                        now,duration:arrival+rail.dwell+2.75)
                    return
                }
                if !first && (0.8...9.4).contains(arrival) { return }
            }
            if first || age >= 6.4 {
                if let v = scene.vignette, v.time < 2.2, now-lastStory > 19 {
                    lastStory = now
                    let e = w.journal.last { $0.story == v.id && $0.epoch == w.epoch && $0.era == w.era }
                    let tale = Legend.book[v.id]
                    let follow = v.id == 0 && w.era == .camp && !v.changed
                    cut(RiverShot(v.tile,tale.title,tale.text(in:w.era,changed:v.changed),follow ? .lead : .scene,event:e?.id),
                        now,duration:max(7.5,11-v.time))
                    return
                }
                if changed && !first, let e = w.journal.last(where:{
                    $0.id > lastID && ($0.kind == .research || $0.kind == .settlement)
                }) {
                    cut(RiverShot(e.tile,e.title,e.text,event:e.id),now,duration:9)
                    return
                }
            }
            if !first && now < deadline { return }
        }
        let stops = Self.places(w)
        for _ in stops.indices {
            let next = stops[cursor % stops.count]
            cursor = (cursor+1) % stops.count
            if next.tile == shot?.tile && next.subject == shot?.subject { continue }
            cut(next,now,duration:12)
            return
        }
    }
}
extension RiverTour {
    private static func places(_ world: World) -> [RiverShot] {
        let era = world.era
        let latest = world.journal.last { $0.epoch == world.epoch &&
            ($0.kind == .origin || $0.kind == .rebirth || $0.kind == .era) }
        let heart = era == .camp ? world.economy.campTile : era == .village ? 12 : World.stationTile
        let heartText = [
            "帐篷搭在离河不远的地方。有人生火，有人寻草，等天亮再商量要不要留下。",
            world.route == .pasture ? "换牧的队伍把干草和羊毛留在集散棚，下一支车队会在这里歇脚。" :
                "收好的麦子运进谷仓，村里渐渐有了人家。",
            "驿骑从门楼下穿过。过许多年，城门的名字还会留在这里。",
            "拱形棚顶下的站台，等着一列会吐白汽的车。",
            "列车改走高架以后，小镇的老路还从脚下穿过。",
            "悬浮舱下方留着一道空隙。车到哪里，轨道上的灯就亮到哪里。"
        ]
        var result = [RiverShot(heart,world.tiles[heart].name + "的日常",heartText[era.rawValue],event:latest?.id)]
        if era >= .steam {
            let equipment = ["蒸汽推动吊钩，煤烟从红砖厂房的烟囱里散开。","传送带送来下一件货物，机械臂转身分拣。",
                             "装配厅的灯亮了。运载车沿着老路，把部件送向发射场。"]
            result.append(RiverShot(17,world.tiles[17].name + "开工了",equipment[era.rawValue-3]))
        }
        if let dog = world.dog, let lead = world.flock.first {
            let hint = dog.name + "认得每一只羊。谁落在后面，它就跑到谁身后去。"
            result.append(RiverShot(World.tile(at:dog.x),"牧羊犬" + dog.name,hint,.dog,event:dog.firstReturn))
            if era <= .village {
                result.append(RiverShot(World.tile(at:lead.x),"跟着领头羊",
                    "雨后，羊群沿着草色找路。" + world.shepherdName + "记下了水草最好的地方。",.lead))
            }
        }
        if let route = world.journal.last(where: { $0.kind == .route && $0.epoch == world.epoch }) {
            result.append(RiverShot(route.tile,"当初为什么选择这里",route.text,event:route.id))
        }
        if era > .camp {
            let bridge = ["",world.ferryOnly ? "木桥被冲走了。两岸的人靠一只小舟来回。" : "木栈桥把两岸连在了一起。",
                          "石拱把驿道托过了河面。","铁轨落在一排三角形的钢梁上。",
                          "桥上是列车，桥下的渡船仍在往来。","悬浮轨道越过河湾，旧渡口还在桥墩之间。"]
            result.append(RiverShot(World.fordTile,world.ferryOnly ? "渡娘的小船" : "河水从桥下经过",bridge[era.rawValue]))
        }
        if let local = world.journal.last(where:{ $0.epoch == world.epoch && $0.ceremony == .homecoming && $0.homeland == world.homeland }) {
            result.append(RiverShot(local.tile,local.title,local.text,event:local.id))
        }
        if let relic = world.relic, let find = world.find(relic.item) {
            result.append(RiverShot(relic.tile,"旧址上的" + relic.name,relic.item.trace,.heritage,event:find.event))
        }
        if world.ribbon {
            result.append(RiverShot(3,"老树与红布","每到开春第一场雨，孩子们就来给这棵树系一条新布。",event:world.economy.ribbonCause))
        }
        if world.economy.protected {
            result.append(RiverShot(world.conductorTile,"等雷的塔","几次雷击过后，工匠把导体装到了高处。下一道雷会沿着它走。",
                                    event:world.discovery(of:.conductors)?.id))
        }
        if era == .orbital {
            let launch = world.journal.last { $0.kind == .launch && $0.epoch == world.epoch }
            result.append(RiverShot(World.launchTile,launch == nil ? "等一个发射窗口" : "第一次升空的地方",
                                    launch?.text ?? "工人正在检查连接口。看看发射架上的运载器装到了哪一步。",event:launch?.id))
        }
        if let tech = world.economy.studying {
            result.append(RiverShot(tech.place(in:world),"正在研究" + tech.label(in:world),tech.use(in:world) + "。"))
        }
        return result
    }
}
