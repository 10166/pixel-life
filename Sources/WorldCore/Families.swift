import Foundation

public enum LifeStage: String, Codable, Sendable {
    case child = "孩子", apprentice = "学徒", adult = "居民", elder = "长者"
}

/// Resident IDs are stable household slots. When an elder passes on a
/// craft, the camera and friend links stay with that family. Historic scenes
/// retain their own copies of the elder's name, appearance and work.
public struct Household: Codable, Sendable, Equatable {
    public internal(set) var days: Int
    public internal(set) var generation: Int
    public internal(set) var mentor: String?

    init(_ id: Int, child: Bool) {
        days = child ? 6+id%9 : (id < 6 ? [75,51,36,88,62,0][id] : 26+(id*41)%98)
        generation = 1
    }

    var stage: LifeStage {
        switch days {
        case ..<24: return .child
        case ..<48: return .apprentice
        case ..<124: return .adult
        default: return .elder
        }
    }
}

extension Resident {
    public var stage: LifeStage { family?.stage ?? (child ? .child : .adult) }
    public var generation: Int { family?.generation ?? 1 }
    public var lineage: String? {
        guard let teacher = family?.mentor else { return nil }
        return "第 \(generation) 代，跟\(teacher)学\(craft)。"
    }
    public var craft: String {
        switch skill {
        case .sheep: "放牧"
        case .food: "照看田地"
        case .carry: "辨认路标"
        case .watch: "巡夜"
        case .build, .repair: "丈量木料"
        case .learn: "认星"
        default: "修理工具"
        }
    }
}

extension World {
    /// A separate deterministic name stream keeps naming independent of
    /// the weather and resource economy. Try every pair at most once.
    private func successor(to id: Int, generation: Int) -> String {
        let roots = ["林","江","石","时","乔","陆","白","安","秋","夏","桑","蓝","南","谷","齐","顾"]
        let ends = ["霁","宁","珂","桃","苗","荷","蘅","舟","帆","禾","灯","雨","曦","渔","桥","野"]
        var lot = Dice(seed:seed &+ UInt64(id)*337 &+ UInt64(generation) &* 0xab11)
        let start = lot.pick(256)
        for step in 0..<256 {
            let n = (start+step*31)%256
            let name = roots[n/16]+ends[n%16]
            if !people.contains(where:{ $0.name == name }) { return name }
        }
        return "小苇"
    }

    mutating func familiesGrow() {
        for i in people.indices {
            var family = people[i].family ?? Household(i,child:people[i].child)
            let previous = family.stage
            let oldName = people[i].name
            let craft = people[i].craft
            family.days += 1
            let term = 155 + (i*13+family.generation*7)%47
            if family.days >= term {
                family.days = 0
                family.generation += 1
                family.mentor = oldName
                let newcomer = successor(to:i,generation:family.generation)
                people[i].name = newcomer
                people[i].job = .play
                people[i].target = people[i].x
                people[i].lockUntil = tick+24
                people[i].lastEvent = "\(oldName)把手艺传给了\(newcomer)。他们常一起去\(tiles[people[i].home].name)。"
            }
            people[i].family = family
            people[i].child = family.stage == .child
            guard family.stage != previous else { continue }
            let name = people[i].name
            let place = Self.tile(at:people[i].x)
            let text: String
            let title: String
            switch family.stage {
            case .child:
                title = name + "接过了手艺"
                text = "\(oldName)坐在门口，教\(name)\(craft)。孩子记得，老师\(people[i].habit)。"
            case .apprentice:
                title = name + "当上了学徒"
                text = name + "第一次独自去" + tiles[place].name + "学" + craft + "。"
                people[i].lockUntil = tick
            case .adult:
                title = name + "独当一面"
                text = name + "已经能教别人" + craft + "了。"
            case .elder:
                title = name + "的旧手艺"
                text = "\(name)把\(craft)的诀窍记下来，等下一个孩子来读。"
            }
            people[i].lastEvent = text
            // Only the shepherd and the first stargazer get family chapters
            // in the public chronicle. Every person's own panel keeps their news.
            if (i == 0 || i == 5) && (family.stage == .child || family.stage == .apprentice) {
                record(.tradition,title,text,at:place,capture:true)
            }
        }
    }
}
