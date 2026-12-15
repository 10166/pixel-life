import Foundation

public enum PastureAnimal: Equatable, Sendable, Hashable {
    case dog
    case sheep(Int)
}

public enum HerdTask: String, Codable, Sendable {
    case waiting = "守着羊群"
    case following = "跟着牧人"
    case fetching = "寻找落单的羊"
    case escorting = "带羊归队"
    case sheltering = "回老树下避雨"
}

/// The dog has its own continuous journey. No extra random numbers are consumed
/// by the herding rules, and no screen coordinates enter this state.
public struct Sheepdog: Equatable, Codable, Sendable {
    public internal(set) var x: Double
    public internal(set) var target: Double
    public internal(set) var task: HerdTask = .following
    public internal(set) var facingRight = true
    public internal(set) var escort: Int?
    public internal(set) var broughtHome = 0
    public internal(set) var firstReturn: Int?
    var reconsider = 0
    var restUntil = 0
    public let coat: Int
    public let name: String
    public var moving: Bool { abs(target-x) > 0.0008 }

    init(x: Double, seed: UInt64, epoch: Int) {
        self.x = x
        target = x
        let kind = Int(seed%6) + (epoch-1)%6
        coat = kind%3
        name = ["豆子","阿团","黑麦","小粟","雪团","墨点"][kind%6]
    }

    func valid(flock: [Sheep]) -> Bool {
        guard !flock.isEmpty, (0...1).contains(x), (0...1).contains(target),
              (0...2).contains(coat), !name.isEmpty, name.count < 12,
              (0...1_000_000_000_000).contains(broughtHome),
              (0...1_000_000_000_000).contains(reconsider),
              (0...1_000_000_000_000).contains(restUntil),
              (0...1_000_000_000_000).contains(firstReturn ?? 0) else { return false }
        if let escort {
            return escort > 0 && flock.indices.contains(escort) && (task == .fetching || task == .escorting)
        }
        return task != .fetching && task != .escorting
    }
}

extension World {
    public var shepherd: Resident? { people.first { $0.skill == .sheep } }
    public func name(of animal: PastureAnimal) -> String {
        switch animal {
        case .dog: dog?.name ?? "牧羊犬"
        case .sheep(let id): ["团子","麦穗","白石","杏仁","雪饼","豆花","云朵","米糕"][max(0,min(7,id))]
        }
    }

    public func flockDescription(_ subject: PastureAnimal) -> String {
        let here = name(of:subject), guide = name(of:.dog)
        switch subject {
        case .dog:
            guard let dog else { return "" }
            let straggler = dog.escort.map { name(of:.sheep($0)) } ?? "小羊"
            switch dog.task {
            case .fetching: return straggler + "离羊群太远了，" + guide + "正绕到它身后。"
            case .escorting: return guide + "放慢脚步，陪" + straggler + "走回领头羊身边。"
            case .sheltering: return "雨声淹没了脚步声，" + guide + "在老树下等最后一只羊。"
            case .following: return guide + "竖起耳朵，追着" + shepherdName + "的脚步跑。"
            case .waiting: return guide + "守在草场边，眼睛跟着羊群转。"
            }
        case .sheep(let id):
            guard flock.indices.contains(id) else { return "" }
            let sheep = flock[id]
            if dog?.escort == id {
                return dog?.task == .escorting ? here + "认出了" + guide + "，跟它一起往回走。" :
                    here + "发现自己走远了，" + guide + "正赶来找它。"
            }
            let wet = weather.isWet || tiles[Self.tile(at:sheep.x)].rain > 0
            if wet { return "雨珠顺着羊毛滚下来，" + here + "往老树下挤了挤。" }
            if sheep.grazing { return here + "低着头，在" + tiles[Self.tile(at:sheep.x)].name + "挑最嫩的草尖吃。" }
            return id == 0 ? "领头羊闻到新草的味道，正往" + tiles[Self.tile(at:sheep.target)].name + "走。" :
                here + "跟着领头羊，在小路上慢慢走。"
        }
    }

    mutating func callDog() {
        guard let lead = flock.first else { dog = nil; return }
        dog = Sheepdog(x:max(0.009,lead.x-0.014),seed:seed,epoch:epoch)
    }

    mutating func tendFlock() {
        if dog == nil { callDog() }
        guard var helper = dog, let lead = flock.first else { return }
        var arrived: Int?
        if let id = helper.escort {
            let x = flock[id].x
            let gap = x - lead.x
            if abs(gap) <= 0.021 {
                // A stray can return on its own before the dog gets there.
                if helper.task == .escorting {
                    helper.broughtHome += 1
                    if helper.firstReturn == nil { arrived = id }
                }
                helper.escort = nil
                helper.restUntil = tick + 65
                helper.reconsider = 0
            } else {
                let side = gap > 0 ? 1.0 : -1.0
                helper.target = max(0.007,min(0.4,x+side*0.009))
                if helper.task == .fetching && abs(helper.target-helper.x) < 0.004 {
                    helper.task = .escorting
                }
                if helper.task == .escorting {
                    flock[id].target = max(0.008,min(0.36,lead.x+side*0.006))
                }
            }
        }
        if helper.escort == nil && tick >= helper.reconsider {
            helper.reconsider = tick + 9
            var gap = 0.051
            if tick >= helper.restUntil {
                for i in flock.indices.dropFirst() where abs(flock[i].x-lead.x) > gap {
                    helper.escort = i
                    gap = abs(flock[i].x-lead.x)
                }
            }
            if let id = helper.escort {
                helper.task = .fetching
                helper.target = flock[id].x
            } else if weather.isWet || tiles[Self.tile(at:lead.x)].rain > 0 {
                helper.task = .sheltering
                helper.target = Self.center(3)-0.021
            } else if let shepherd, abs(shepherd.x-lead.x) < 0.095 && (tick-dawn)%215 < 94 {
                helper.task = .following
                helper.target = max(0.01,shepherd.x + (shepherd.facingRight ? -0.012 : 0.012))
            } else {
                helper.task = .waiting
                helper.target = lead.x + (lead.x < 0.025 || !lead.facingRight ? 0.015 : -0.015)
            }
        }
        let speed = helper.task == .fetching ? 0.0036 : (helper.task == .escorting ? 0.0018 : 0.0024)
        let d = helper.target-helper.x
        helper.x += max(-speed,min(speed,d))
        helper.facingRight = helper.moving ? d > 0 : lead.x >= helper.x
        dog = helper
        if let id = arrived {
            let place = Self.tile(at:lead.x)
            let stray = name(of:.sheep(id))
            let note = helper.name + "把" + stray + "带回了羊群。" + shepherdName + "伸手数了两遍，一只也没有少。"
            if let herder = shepherd { people[herder.id].lastEvent = note }
            dog?.firstReturn = nextID + 1
            let cause = journal.last { $0.epoch == epoch && $0.cast?.spell == .rain && $0.tile < 6 && tick-$0.tick < 300 }
            record(.rescue,"一只也没有少",note,at:place,cause:cause?.id,capture:true)
        }
    }
}
