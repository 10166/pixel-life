import Foundation

public struct Sheep: Codable, Equatable, Identifiable, Sendable {
    public let id: Int
    public internal(set) var x: Double
    public internal(set) var target: Double
    public internal(set) var grazing = false
    public internal(set) var facingRight = true
    public internal(set) var nextChoice = 0
    init(id: Int, x: Double) { self.id = id; self.x = x; self.target = x }
}

extension Resident {
    public func task(in world: World) -> String {
        if world.trader(self), let stall = world.economy.market { return "把" + stall.goods + "送去互市" }
        if job == .work {
            return world.route == .pasture && world.era == .village ? "剪羊毛" : world.era.trade
        }
        if job == .learn, let tech = world.economy.studying {
            if child && tech == .knots { return "学着给草绳打结" }
            return (child ? "学" : "研究") + tech.label(in:world)
        }
        if job == .carry && world.era == .orbital { return "运送卫星组件" }
        return job.rawValue
    }
    public func reason(in world: World) -> String {
        if world.trader(self) { return "今天是两地交换蓝麦和羊毛的日子" }
        return switch job {
        case .food: world.food < 2 * world.people.count ? "余粮不足两日，大家先去找吃的" : "趁天色还好，给晚归的人留一份"
        case .sheep: world.weather.isWet ? "雨快下大了，先数一遍羊" : "领头羊发现了一片嫩草"
        case .build: "给下一户人家留个住处"
        case .learn: child && world.economy.studying == .knots ? "每打一个结，就记下一只回来的羊" : world.need
        case .watch: "夜里也要有人看着河面"
        case .work: ["天亮后也许要迁营","河湾到了忙碌的季节","下一班驿骑就要到了","火车进站前得添满燃料","末班车之前，包裹要送到北门","发射场等着最后一次检查"][world.era.rawValue]
        case .carry: world.era == .orbital ? "装配厅刚送来一个新部件" : "粮仓与工坊需要补给"
        case .hide: "附近有火，先到安全的地方去"
        case .repair: "风雨过后，屋顶还漏着水"
        case .play: "芦苇丛里有一点绿光"
        case .observe: "天空里那颗星星在走动"
        }
    }
    public var carrying: String {
        switch job {
        case .food: "果篮"
        case .sheep: "牧杖"
        case .carry: "背箱"
        case .learn: "手记"
        case .build, .repair: "木料"
        case .watch: "提灯"
        default: "轻装"
        }
    }
}

extension World {
    mutating func addResident(near origin: Int? = nil) {
        let roots = ["阿","林","江","白","乔","小","秋","时","孟","陆","余","岑","甘","谷","齐","顾"]
        let ends = ["南","芒","月","棠","葵","悠","青","沐","雨","春","莺","星","田","野","遥","竹"]
        let id = people.count
        var name = ""
        repeat { name = roots[dice.pick(roots.count)] + ends[dice.pick(ends.count)] }
        while people.contains(where: { $0.name == name })
        let home = origin ?? (105 + dice.pick(49))/10
        let offset = Double(dice.pick(13)-6)/256
        var person = Resident(id, home: home, x: Self.center(home) + offset, name: name)
        person.lastEvent = "从" + tiles[home].name + "加入了苇湾。"
        people.append(person)
    }

    mutating func decide(for i: Int) {
        let p = people[i]
        let location = Self.tile(at: p.x)
        let danger = tiles[location].fire > 0
        let job: Job
        let place: Int
        if danger {
            job = .hide
            place = location < 12 ? min(21, location+1) : location-1
        } else if food < 2*people.count && p.skill != .sheep {
            job = .food
            place = dice.pick(2) == 0 ? 7 : 4
        } else if p.skill == .sheep && !flock.isEmpty {
            job = .sheep
            place = Self.tile(at: flock[i % flock.count].x)
        } else if i == 2 && !p.child, let market = economy.market, market.trading(on:day) {
            job = .carry
            place = abs(p.x-Self.center(market.tile)) < 0.05 ? Self.fordTile : market.tile
        } else if p.child && dice.pick(4) > 0 {
            job = .play
            place = era == .camp ? 3 : 9
        } else if p.skill == .build && tiles.contains(where: { $0.fire > 0 || $0.crater > 0 }) {
            job = .repair
            place = tiles.first(where: { $0.fire > 0 || $0.crater > 0 })?.id ?? p.home
        } else if dice.pick(6) == 0 {
            job = .watch
            place = p.home
        } else {
            switch p.skill {
            case .food:
                job = .food
                place = route == .pasture ? 2 + dice.pick(4) : 7 + dice.pick(3)
            case .carry:
                job = .carry
                place = p.x < 0.59 ? (era == .orbital ? 21 : 14) : (era >= .steam ? 10 : 7)
            case .learn:
                job = economy.studying == nil ? .observe : .learn
                place = era >= .electric ? 20 : 12
            case .watch:
                job = .watch
                place = (era >= .kingdom ? 13 : 9) + dice.pick(4)
            case .build where people.count < 14:
                job = .build
                place = p.home
            default:
                job = .work
                switch era {
                case .camp: place = 11
                case .village: place = route == .pasture ? 8 : 9
                case .kingdom: place = [12,14,17][(i+day/3)%3]
                case .steam: place = [14,17,18,21][(i+day/4)%4]
                case .electric: place = [12,14,17,18,21][(i+day/4)%5]
                case .orbital: place = [12,14,17,20,21][(i+day/4)%5]
                }
            }
        }
        let offset = Double(dice.pick(35)-17) / 1000
        people[i].job = job
        people[i].target = Self.center(place) + offset
        people[i].facingRight = people[i].target >= p.x
        people[i].lockUntil = tick + 45 + dice.pick(109)
    }

    mutating func movePeople() {
        for i in people.indices {
            if tick >= people[i].lockUntil && (!people[i].walking || people[i].lockUntil == 0) {
                decide(for:i)
            }
            let d = people[i].target - people[i].x
            guard d != 0 else { continue }
            let speed: Double = people[i].job == .hide ? 0.004 : (0.00165 + Double(i % 5)*0.0002)
            let change = min(speed, abs(d))
            if change == abs(d) {
                people[i].x = people[i].target
                people[i].lockUntil = max(people[i].lockUntil, tick + 28)
            } else {
                people[i].x += d < 0 ? -change : change
            }
            people[i].distance += change
        }
        for i in flock.indices {
            if tick >= flock[i].nextChoice {
                let tile = Self.tile(at: flock[i].x)
                let shelter = weather.isWet || tiles[tile].rain > 0
                let grass = (0...5).max { a, b in
                    tiles[a].vegetation + (tiles[a].rain>0 ? 42 : 0) <
                    tiles[b].vegetation + (tiles[b].rain>0 ? 42 : 0)
                } ?? 2
                let target = shelter ? Self.center(3) : (i == 0 ? Self.center(grass) : flock[0].target)
                if i == 0 && !shelter { tiles[tile].vegetation = max(28,tiles[tile].vegetation - 3) }
                flock[i].target = max(0.008, min(0.246, target + Double(dice.pick(40)-20)/1000))
                flock[i].nextChoice = tick + 56 + dice.pick(94)
            }
            let d = flock[i].target - flock[i].x
            flock[i].grazing = abs(d) < 0.0012
            if !flock[i].grazing {
                flock[i].x += d > 0 ? 0.0012 : -0.0012
                flock[i].facingRight = d > 0
            }
        }
    }

    /// A presentation copy can limit motion at 16x and during the guided tour.
    /// The caller owns these smoothed coordinates. They are never written to the save.
    public func projected(people positions: [Double], sheep: [Double], dog position: Double? = nil) -> World {
        var copy = self
        for i in people.indices where i < positions.count {
            copy.people[i].x = positions[i]
            let delta = people[i].x-positions[i]
            if abs(delta) > 0.00001 { copy.people[i].facingRight = delta > 0 }
        }
        for i in flock.indices where i < sheep.count {
            copy.flock[i].x = sheep[i]
            if abs(flock[i].x-sheep[i]) > 0.00001 {
                copy.flock[i].facingRight = flock[i].x > sheep[i]
                copy.flock[i].grazing = false
            }
        }
        if let position, var helper = copy.dog {
            if abs(helper.x-position) > 0.0008 {
                helper.target = helper.x
                helper.facingRight = helper.x > position
            }
            helper.x = position
            copy.dog = helper
        }
        return copy
    }
}
