import Foundation

/// A name given by three consecutive visits belongs to the place. These raw
/// values match the original saved place names, including on the first edition.
public enum Custom: String, CaseIterable, Codable, Sendable, Identifiable {
    case water = "雨树"
    case light = "雷丘"
    case seeds = "常青坡"
    case kite = "风口"
    case vigil = "守桥人"
    case stones = "星落坡"

    public var id: Self { self }
    public var festival: String {
        switch self {
        case .water: "听雨会"
        case .light: "点灯夜"
        case .seeds: "留种日"
        case .kite: "纸鸢节"
        case .vigil: "守望夜"
        case .stones: "拾星夜"
        }
    }
    public var night: Bool { self == .light || self == .vigil || self == .stones }

    func origin(at place: String) -> String {
        let start: String
        switch self {
        case .water: start = place + "接连下了三场雨。"
        case .light: start = "第三次雷声过去，" + place + "的人点亮了灯。"
        case .seeds: start = place + "的草木接连三次抽出新芽。"
        case .kite: start = "风第三次吹过" + place + "，孩子们带来了纸和线。"
        case .vigil: start = place + "先后三次亮起了守护的微光。"
        case .stones: start = "第三颗小陨石落在" + place + "，人们捡起了碎石。"
        }
        return start + "往后每到" + festival + "，人们都会来这里" + action + "。"
    }

    public var action: String {
        switch self {
        case .water: "用一片大叶子把水引进陶罐"
        case .light: "点亮第一盏灯，让灯火一路传下去"
        case .seeds: "把最后一把种子分给路过的人"
        case .kite: "迎着风，把一只纸鸢送上树梢"
        case .vigil: "撑起一架灯棚，为晚归的人留光"
        case .stones: "把路边捡来的亮石子排成星座"
        }
    }
    public var ending: String {
        switch self {
        case .water: "孩子们闭上眼睛，听见了好久以前的那场雨。"
        case .light: "一阵风吹过，地上的光像一道走得很慢的闪电。"
        case .seeds: "明年开花的地方，就能看出他们走过哪条路。"
        case .kite: "线收回来时，尾巴上多了一片叶子。"
        case .vigil: "等到最后一个人回家，才肯摘下门边的灯。"
        case .stones: "人人都认识其中最好找的一颗，它是从天上掉下来的。"
        }
    }

    public func celebrant(in world: World) -> Resident? {
        let ideal = world.people.first { person in
            switch self {
            case .water, .kite: return person.child
            case .light: return person.skill == .build
            case .seeds: return person.skill == .food
            case .vigil: return person.skill == .watch
            case .stones: return person.skill == .learn
            }
        }
        return ideal ?? world.people.first
    }
}

extension Spell {
    public var custom: Custom {
        switch self {
        case .rain: .water
        case .bolt: .light
        case .grow: .seeds
        case .wind: .kite
        case .shield: .vigil
        case .meteor: .stones
        }
    }
}

extension Tile {
    public var custom: Custom? { Custom(rawValue:memory) }
}

extension World {
    /// A 96-day year has room for one date per plot with a four-day gap.
    /// The same place celebrates on the same day across all generations.
    public func festivalDay(at tile: Int) -> Int {
        1 + 4 * ((max(0,min(23,tile))*7 + Int(seed%24))%24) + Int((seed/24)%4)
    }

    public func daysToFestival(at tile: Int) -> Int? {
        guard tiles.indices.contains(tile), tiles[tile].custom != nil else { return nil }
        return (festivalDay(at:tile) - 1 - (day-1)%96 + 96)%96
    }

    public func naming(of tile: Int) -> Entry? {
        guard tiles.indices.contains(tile), let rite = tiles[tile].custom else { return nil }
        return journal.last { $0.tile == tile && $0.naming == rite }
    }

    mutating func celebratePlace() {
        guard disaster == nil, (day-1)%4 == Int((seed/24)%4) else { return }
        for tile in tiles {
            guard let tradition = tile.custom, daysToFestival(at:tile.id) == 0 else { continue }
            let lately = naming(of:tile.id)
            // The naming scene is the first celebration. During fast travel
            // leave enough time for it to finish before scheduling the next.
            if let lately, lately.epoch == epoch && day-lately.day < 4 { return }
            let resident = tradition.celebrant(in:self)
            let person = resident?.name ?? "守夜人"
            let text = person + tradition.action + "。" + tradition.ending
            if let id = resident?.id { people[id].lastEvent = tradition.ending }
            record(.festival,tile.name + "的" + tradition.festival,text,at:tile.id,
                   cause:lately?.id,capture:true,ceremony:.custom)
            return
        }
    }
}
