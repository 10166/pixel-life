import WorldCore

/// Screen-space separation only. World coordinates remain continuous, so a
/// resize, a history replay or an inspector cannot alter a resident's trip.
public struct StreetLayout: Sendable {
    public let width: Int
    public let people: [Int]
    public let flock: [Int]
    public let visible: [Int]
    public let actor: Int?
    public let concert: Concert?
    public let dog: Int?
    public let animals: [PastureAnimal]
    let gathering: Gathering?

    /// A short scene opens a space in the street. The adjustment lives only
    /// in this projected layout, used for both drawing and hit testing.
    struct Gathering: Sendable {
        let center, radius, width: Int

        init?(_ frame: CeremonyFrame?, width: Int, reduced: Bool) {
            guard let frame, frame.active else { return nil }
            let span: Int
            switch frame.event {
            case .homecoming: center = frame.gatheringCenter(width:width); span = 31
            case .custom: center = frame.fairCenter(width:width)+3; span = 36
            case .ribbon: center = Corridor(width:width).center(3)+4; span = 23
            case .firstStar: center = Int((World.center(frame.tile)+0.032)*Double(width)); span = 27
            case .reception: center = Corridor(width:width).center(World.launchTile)-7; span = 26
            default: return nil
            }
            self.width = width
            let t = reduced ? 1 : min(1,max(0,min(frame.age,7.8-frame.age)/1.3))
            radius = Int((Double(span)*t*t*(3-2*t)).rounded())
        }

        init(_ frame: MeetingFrame, width: Int, reduced: Bool) {
            self.width = width
            center = frame.center(width)
            let t = frame.clock(reduced)
            let span: Int = frame.scene == .ferry ? 76 : 46
            radius = Int(Double(span)*min(1,max(0,min(t,MeetingFrame.duration-t))))
        }

        init(_ concert: Concert, width: Int) {
            self.width = width
            center = concert.center(width)
            radius = Int((56*concert.ease).rounded())
        }

        func move(_ x: Int) -> Int {
            let gap = x-center
            let d = abs(gap)
            let reach = 145
            guard d < reach && radius > 0 else { return x }
            let offset = radius*(reach-d)/reach
            if center < radius+14 { return max(center+radius,x+offset) }
            if width-center < radius+14 { return min(center-radius,x-offset) }
            return min(width-10,max(10,x+(gap < 0 ? -offset : offset)))
        }

        func direction(at x: Int) -> Bool? {
            guard radius >= 14 && abs(x-center) < radius+45 else { return nil }
            return center > x
        }
    }

    public init(_ world: World, width: Int, selected: Int? = nil,
                animal: PastureAnimal? = nil, ceremony: CeremonyFrame? = nil, reduced: Bool = false,
                music: Concert? = nil, meeting: MeetingFrame? = nil) {
        self.width = width
        var arranged = Self.arrange(world.people.map(\.x),width:width,spacing:14)
        if let meeting, let principal = meeting.actor(in:world) {
            actor = principal
            concert = nil
            let stage = Gathering(meeting,width:width,reduced:reduced)
            gathering = stage
            arranged = arranged.map(stage.move)
            arranged[principal] = meeting.position(width:width,reduced:reduced)
        } else if let music, !reduced,world.disaster == nil, ceremony == nil,
           arranged.indices.contains(music.player) {
            actor = music.player
            concert = music
            let clearing = Gathering(music,width:width)
            gathering = clearing
            let player = music.position(arranged[music.player],width:width)
            let original = arranged
            arranged = arranged.map(clearing.move)
            for (i,id) in music.dancers.prefix(2).enumerated() where
                arranged.indices.contains(id) && id != music.player && world.people[id].job != .hide {
                let target = max(10,min(width-10,clearing.center+(i == 0 ? -40 : 40)))
                let t = min(1,max(0,(music.progress-0.08)/0.92))
                arranged[id] = original[id]+Int((Double(target-original[id])*t*t*(3-2*t)).rounded())
            }
            arranged[music.player] = player
        } else {
            concert = nil
            actor = ceremony?.actor(in:world)
            gathering = actor == nil ? nil : Gathering(ceremony,width:width,reduced:reduced)
            if let gathering { arranged = arranged.map(gathering.move) }
            if let actor, let x = ceremony?.position(width:width,reduced:reduced) { arranged[actor] = x }
        }
        people = arranged
        var result: [Int] = []
        let performer = actor
        if let performer { result.append(performer) }
        let focus = selected ?? world.people.first { $0.child && $0.job == .observe }?.id
        if let focus, people.indices.contains(focus), focus != performer { result.append(focus) }
        if let concert {
            for index in concert.dancers.prefix(2) where people.indices.contains(index) && !result.contains(index) {
                if !result.contains(where:{ abs(arranged[$0]-arranged[index]) < 10 }) { result.append(index) }
            }
        }
        // Keep sightlines to the elevated maglev, especially in a mature
        // 48-person city. Selection and performances always take priority.
        let platform = Corridor(width:width).station
        let approach = min(148,max(90,width/18))
        for i in people.indices where i != performer && i != focus {
            if concert != nil && result.contains(i) { continue }
            var free = true
            let gap = world.era == .orbital ? (abs(people[i]-platform) < approach ? 25 : 13) : 10
            for other in result where abs(people[other]-people[i]) < gap { free = false; break }
            if free { result.append(i) }
        }
        if let focus, result.first == focus { result.removeFirst(); result.append(focus) }
        visible = result

        // Give the lead sheep, the dog and the watched animal priority on
        // small displays. The hit map is made from the same visible sprites.
        var locations = world.flock.map(\.x)
        if let helper = world.dog { locations.append(helper.x) }
        var herd = Self.arrange(locations,width:width,spacing:20)
        if let gathering { herd = herd.map(gathering.move) }
        var order = Array(world.flock.indices)
        if world.dog != nil { order.insert(world.flock.count,at:0) }
        if case .sheep(let index) = animal, world.flock.indices.contains(index) {
            order.removeAll { $0 == index }
            order.insert(index,at:0)
        }
        var included: [PastureAnimal] = [], occupied: [Int] = []
        for i in order {
            let key: PastureAnimal = i == world.flock.count ? .dog : .sheep(i)
            let natural = max(12,min(width-12,herd[i]))
            let radius = key == .dog ? 19 : 16
            var chosen: Int?, fallback: Int?
            for offset in [0,-4,4,-8,8,-12,12,-16,16,-20,20,-24,24,-28,28,-32,32,-36,36] {
                let u = natural+offset
                if let gathering, abs(u-gathering.center) < gathering.radius { continue }
                if let selected, arranged.indices.contains(selected), abs(u-arranged[selected]) < 15 { continue }
                if u < 12 || u > width-12 || occupied.contains(where:{ abs($0-u) < radius }) { continue }
                if fallback == nil { fallback = u }
                if !result.contains(where:{ abs(arranged[$0]-u) < 12 }) { chosen = u; break }
            }
            guard let position = chosen ?? fallback else { continue }
            herd[i] = position
            occupied.append(position)
            included.append(key)
        }
        dog = world.dog == nil ? nil : herd.removeLast()
        flock = herd
        animals = included
    }

    public func position(of subject: PastureAnimal) -> Int? {
        switch subject {
        case .dog: dog
        case .sheep(let i): flock.indices.contains(i) ? flock[i] : nil
        }
    }

    public func nearestAnimal(to x: Double, within radius: Double = 10) -> PastureAnimal? {
        var answer: PastureAnimal?, gap = radius
        for key in animals {
            guard let u = position(of:key) else { continue }
            let distance = abs(Double(u) - x*Double(width))
            if distance <= gap { answer = key; gap = distance }
        }
        return answer
    }

    public func nearest(to x: Double, within radius: Double = 9) -> Int? {
        let point = x*Double(width)
        let chosen = visible.min { abs(Double(people[$0])-point) < abs(Double(people[$1])-point) }
        guard let chosen, abs(Double(people[chosen])-point) <= radius else { return nil }
        return chosen
    }

    /// Pool adjacent violators on (centre - rank * spacing). Each cluster
    /// shares its overlap equally. Limit displacement on narrow screens.
    private static func arrange(_ coordinates: [Double], width: Int, spacing: Int) -> [Int] {
        var result = coordinates.map { Int(($0*Double(width)).rounded()) }
        guard result.count > 1 else { return result }
        let order = result.indices.sorted { result[$0] < result[$1] }
        var pools: [(total:Int,count:Int)] = []
        pools.reserveCapacity(result.count)
        for (rank,id) in order.enumerated() {
            var total = result[id] - rank*spacing
            var count = 1
            while let last = pools.last, last.total*count > total*last.count {
                total += last.total
                count += last.count
                pools.removeLast()
            }
            pools.append((total,count))
        }
        let cap = min(36,max(7,width/64))
        var rank = 0
        for pool in pools {
            let start = Int((Double(pool.total)/Double(pool.count)).rounded())
            for _ in 0..<pool.count {
                let id = order[rank], natural = result[id]
                let offset = max(-cap,min(cap,start+rank*spacing-natural))
                result[id] = min(width-8,max(8,natural+offset))
                rank += 1
            }
        }
        return result
    }
}
