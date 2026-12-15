/// Rescue stops on the same river as the simulation. Coordinates are
/// measured in art pixels along the floodplain, independent of screen size.
public enum Refuge: String, Codable, Sendable, CaseIterable, Identifiable {
    case tram = "水下站台", garden = "天台菜园", relay = "海岬电台"
    public var id: Self { self }
    public var position: Int {
        switch self { case .tram: 172; case .garden: 821; case .relay: 1_064 }
    }
    public var group: Int {
        switch self { case .tram: 3; case .garden: 2; case .relay: 1 }
    }
    public var symbol: String {
        switch self { case .tram: "tram"; case .garden: "leaf"; case .relay: "antenna.radiowaves.left.and.right" }
    }
    public var whisper: String {
        switch self {
        case .tram: "末班车开不走了。有人在雾气蒙住的玻璃上画了三张脸。"
        case .garden: "排水管里传来两个声音。他们在数天台上熟透的番茄。"
        case .relay: "海风把天线吹弯了。守台人每晚仍在同一刻报时。"
        }
    }
    public var reply: String {
        switch self {
        case .tram: "「请再摇一下铃。我妹妹说这声音跟回家的列车一模一样。」"
        case .garden: "「口袋里的种子都还活着。等放晴了，在窗边给我留一块地。」"
        case .relay: "「喂？真的有人听见了？街灯灭了以后，我一直在报时。」"
        }
    }
    public var gift: String {
        switch self { case .tram: "一串铜铃"; case .garden: "一袋种子"; case .relay: "一卷录音带" }
    }
}

public enum SafeHaven: String, Codable, Sendable, CaseIterable, Identifiable {
    case lights = "沿河点灯", passage = "向海发报"
    public var id: Self { self }
    public var title: String { self == .lights ? "灯火连成了街" : "雾里传来汽笛" }
    public var story: String {
        self == .lights ? "一扇窗，两扇窗。有人在桥那头照着我们的节奏，把灯也点亮了。"
                        : "雾里有一声汽笛。小船绕过桥墩，甲板上有人挥着褪色的黄雨衣。"
    }
}

public enum RadioOrder: Sendable {
    case answer, depart(Refuge), tune(Int), finish(SafeHaven)
    case pause, speed, automatic, rebuild
}

/// Preserve the names, addresses and state of the actual town before the
/// damage is applied. Record identifiers point into the same chronicle.
public struct Nightfall: Codable, Equatable, Sendable {
    public let epoch, day, tick, fault, witness: Int
    public let seed: UInt64
    public let prior: Era
    public let route: Route
    public let place: String
    public let crew: [Int]
    public let names: [String]
    public let stages: [LifeStage]
    public let blocks: [Int]
    public let ground: [Int]
    public fileprivate(set) var recovered: Int

    init(_ w: World, fault: Int, witness: Int, prior: Era, recovered: Int = 0) {
        epoch = w.epoch
        seed = w.seed
        route = w.route
        day = w.day
        tick = w.tick
        self.fault = fault
        self.witness = witness
        self.prior = prior
        self.recovered = recovered
        place = w.tiles[fault].name
        // Keep the first adult on the road, then choose the nearest actual
        // households to each stop. The eighth person tends the station.
        var pool = w.people
        var selected: [Resident] = []
        let route = [LastLight.shelter] + Refuge.allCases.flatMap { Array(repeating:$0.position,count:$0.group) } + [LastLight.shelter]
        for position in route where !pool.isEmpty {
            let x = LastLight.bank(Double(position))
            func score(_ r: Resident) -> Double {
                abs(r.x-x) + ((selected.isEmpty || selected.count == 7) && r.child ? 2 : 0)
            }
            let i = pool.indices.min { score(pool[$0]) < score(pool[$1]) }!
            selected.append(pool.remove(at:i))
        }
        crew = selected.map(\.id)
        names = selected.map(\.name)
        stages = selected.map(\.stage)
        blocks = w.tiles.compactMap { $0.site != nil ? $0.id : nil }
        ground = w.tiles.map { $0.ground.water ? -1 : $0.altitude }
    }

    func valid(_ nextID: Int) -> Bool {
        (1...1_000_000_000_000).contains(epoch) && (1...1_000_000_000_000).contains(day) &&
        (0...1_000_000_000_000).contains(tick) && (0...1_000_000_000).contains(recovered) &&
        (0..<24).contains(fault) && (0...nextID).contains(witness) && place.count <= 128 &&
        crew.count == 8 && Set(crew).count == 8 && crew.allSatisfy { (0..<48).contains($0) } &&
        names.count == crew.count && stages.count == crew.count && names.allSatisfy { !$0.isEmpty && $0.count <= 64 } &&
        ground.count == 24 && ground.allSatisfy { (-1...3).contains($0) } &&
        blocks.count <= 24 && Set(blocks).count == blocks.count && blocks.allSatisfy { (0..<24).contains($0) }
    }
}

public struct LastLight: Codable, Equatable, Sendable {
    public enum Phase: String, Codable, Sendable {
        case incoming, home, outbound, searching, escort, decision, dawn
    }
    public static let length = 1_248
    public static let shelter = 545
    public static let searchTicks = 175
    public static let restTicks = 65
    public static let decisionTicks = 300
    public static let sunriseTicks = 200
    public static let restoreTicks = 30
    public static let ringTicks = 45
    /// Project the long tracking shot back onto the actual town. The clock
    /// tower stands on the station platform and the tram stops at the ford.
    public static func bank(_ position: Double) -> Double {
        let a = Double(Refuge.tram.position), b = Double(shelter), c = Double(Refuge.garden.position)
        let d = Double(Refuge.relay.position)
        func between(_ lo: Double, _ hi: Double, _ l: Double, _ r: Double) -> Double {
            l + (r-l)*min(1,max(0,(position-lo)/(hi-lo)))
        }
        let ford = World.center(World.fordTile), north = World.center(World.stationTile)
        if position < a { return between(0,a,0,ford) }
        if position < b { return between(a,b,ford,north) }
        if position < c { return between(b,c,north,World.center(18)) }
        if position < d { return between(c,d,World.center(18),World.center(World.launchTile)) }
        return between(d,Double(length),World.center(World.launchTile),1)
    }

    public let region: Homeland
    public let caller: String
    public let cause: Calamity?
    public let tuning: Int
    public private(set) var origin: Nightfall?
    public private(set) var restoringAt: Int?
    public fileprivate(set) var connected = true
    public private(set) var paused = false
    public private(set) var fast = false
    public private(set) var automatic = true
    public private(set) var phase = Phase.incoming
    public private(set) var elapsed = 0
    public private(set) var age = 0
    public private(set) var target: Refuge?
    public private(set) var rescued: [Refuge] = []
    public private(set) var heard: [Refuge] = []
    public private(set) var ending: SafeHaven?
    public private(set) var dial = 500
    public private(set) var tuned = 0
    fileprivate var previous: Int?

    init(region: Homeland, caller: String, cause: Calamity?, tuning: Int, origin: Nightfall? = nil) {
        self.origin = origin
        self.region = region
        self.caller = caller
        self.cause = cause
        self.tuning = tuning
    }

    public var hurrying: Bool { fast && walking }
    public var restoring: Bool { phase == .dawn && age >= (restoringAt ?? Self.sunriseTicks) }
    public var restoreAge: Int { restoring ? age-(restoringAt ?? Self.sunriseTicks) : 0 }
    public var dayLabel: String {
        if let origin { return "第 \(origin.epoch) 纪 · 第 \(origin.day) 日断电" }
        return "北门停电旧录"
    }
    public func names(at site: Refuge) -> String {
        guard let names = origin?.names, names.count == 8 else { return "" }
        let range: Range<Int> = site == .tram ? 1..<4 : (site == .garden ? 4..<6 : 6..<7)
        return names[range].joined(separator:"、")
    }
    public var atHome: Int { 2 + rescued.reduce(0) { $0 + $1.group } }
    public var distance: Int { abs((target?.position ?? Self.shelter)-Self.shelter) }
    public var travelTicks: Int { (distance+2)/3 }
    public var walking: Bool { phase == .outbound || phase == .escort }
    public var west: Bool {
        guard let target else { return false }
        return (target.position < Self.shelter) != (phase == .escort)
    }
    public var waitTicks: Int? {
        switch phase {
        case .incoming: max(0,Self.ringTicks-age)
        case .outbound,.escort: max(0,travelTicks-age)
        case .searching: max(0,Self.searchTicks-age)
        case .home where automatic: max(0,Self.restTicks-age)
        case .decision: max(0,Self.decisionTicks-age)
        case .dawn: restoring ? max(0,Self.restoreTicks-restoreAge) : max(0,Self.sunriseTicks-age)
        default: nil
        }
    }
    public func position(fraction: Double = 0) -> Double {
        guard let target else { return Double(Self.shelter) }
        let a = Double(Self.shelter), b = Double(target.position)
        let progress = min(1,(Double(age)+max(0,min(1,fraction)))/Double(max(1,travelTicks)))
        switch phase {
        case .outbound: return a+(b-a)*progress
        case .escort: return b+(a-b)*progress
        case .searching: return b
        default: return a
        }
    }
    public var frequency: Int {
        switch target {
        case .tram: return 154+tuning
        case .garden: return 485-tuning
        case .relay: return 790+tuning
        case nil: return 500
        }
    }
    public var inRange: Bool { phase == .searching && abs(dial-frequency) <= 36 }
    public var strength: Double { max(0,1-Double(abs(dial-frequency))/420) }
    public var title: String {
        switch phase {
        case .incoming: (cause?.rawValue ?? "大停电")+" · 北门告急"
        case .home: rescued.isEmpty ? "在北门集合" : "避难所亮起了灯"
        case .outbound: "前往"+(target?.rawValue ?? "")
        case .searching: (target?.rawValue ?? "")+"的回声"
        case .escort: "带 \(target?.group ?? 0) 人回家"
        case .decision: "天亮前的最后一度电"
        case .dawn: restoring ? "北门重新亮起" : (ending?.title ?? "")
        }
    }
    public var detail: String {
        switch phase {
        case .incoming: "「" + caller + "，听得见吗？" + (origin?.place ?? "北门") + "那边断了电。还有六位邻居没回来，带上那只狗。」"
        case .home: rescued.last.map { "从"+$0.rawValue+"回来的居民，正把湿漉漉的鞋子摆在炉边。" } ??
            caller+"拧亮手电。选一处去找人，也可以让队伍自己探路。"
        case .outbound: target.map { names(at:$0) + "　" + $0.whisper } ?? ""
        case .searching: (target.map { names(at:$0) } ?? "") + "　把指针移进亮区，听一段留言。错过了，牧羊犬也能找到人。"
        case .escort: target.map { heard.contains($0) ? $0.reply : "狗从积水里绕了回来。顺着它的脚印，一行人穿过雨幕。" } ?? ""
        case .decision: "人都到齐了。蓄电池还能支撑一次呼叫，让河对岸或海上的人也看见我们。"
        case .dawn: restoring ? "大家沿着熟悉的街道回家，留下来的人开始修补断掉的线路。" : (ending?.story ?? "")
        }
    }

    private mutating func enter(_ next: Phase) {
        phase = next
        age = 0
        tuned = 0
    }

    private mutating func walk(to site: Refuge) {
        target = site
        dial = site == .garden ? 90 : 500
        enter(.outbound)
    }

    fileprivate mutating func resumeRoute(_ other: LastLight) {
        // Keep the new event, clock, caller and households. Only the route
        // and receiver belong to the old save. Old holds could be hours long.
        guard phase == .home, other.origin == nil, other.ending == nil,
              other.phase != .incoming, other.tuning == tuning else { return }
        phase = other.phase
        target = other.target
        rescued = other.rescued
        heard = other.heard
        dial = other.dial
        tuned = other.tuned
        fast = other.fast
        automatic = other.automatic
        age = (phase == .decision || phase == .home) ? 0 : other.age
        elapsed += age
        origin?.recovered = age
    }

    fileprivate mutating func apply(_ order: RadioOrder) -> Bool {
        guard connected else { return false }
        switch order {
        case .answer:
            guard phase == .incoming else { return false }
            enter(.home)
        case .pause: paused.toggle()
        case .speed:
            guard phase != .dawn && phase != .decision else { return false }
            fast.toggle()
        case .automatic: automatic.toggle()
        case .depart(let site):
            guard phase == .home && !rescued.contains(site) else { return false }
            walk(to:site)
        case .tune(let value):
            guard phase == .searching, (0...1_000).contains(value), dial != value else { return false }
            dial = value
            if !inRange { tuned = 0 }
        case .finish(let route):
            guard phase == .decision else { return false }
            ending = route
            paused = false
            fast = false
            enter(.dawn)
        case .rebuild:
            guard phase == .dawn && !restoring else { return false }
            restoringAt = age
            paused = false
        }
        return true
    }

    fileprivate mutating func step() {
        guard connected, !paused else { return }
        // Leave enough headroom for an unattended beacon, even at 4×.
        elapsed = min(1_000_000_000,elapsed+1)
        age = min(1_000_000_000,age+1)
        switch phase {
        case .home:
            if automatic, age >= Self.restTicks, let site = Refuge.allCases.first(where:{ !rescued.contains($0) }) {
                walk(to:site)
            }
        case .outbound:
            if age >= travelTicks { enter(.searching) }
        case .searching:
            if inRange { tuned += 1 }
            if tuned == 4, let site = target {
                heard.append(site)
                enter(.escort)
            } else if age >= Self.searchTicks { enter(.escort) }
        case .escort:
            if age >= travelTicks, let site = target {
                rescued.append(site)
                target = nil
                enter(rescued.count == Refuge.allCases.count ? .decision : .home)
            }
        case .incoming:
            if age >= Self.ringTicks { enter(.home) }
        case .decision:
            if age >= Self.decisionTicks { _ = apply(.finish(.lights)) }
        case .dawn: break
        }
    }

    func valid(nextID: Int) -> Bool {
        guard (0...100).contains(tuning), !caller.isEmpty, caller.count <= 64,
              nextID >= 0, origin?.valid(nextID) ?? true,
              restoringAt.map({ phase == .dawn && (0...age).contains($0) }) ?? true,
              (0...1_000_000_000).contains(elapsed), (0...elapsed).contains(age),
              (0...1_000).contains(dial), (0...3).contains(tuned),
              tuned <= age, tuned == 0 || inRange,
              previous.map({ $0 > 0 && $0 <= nextID }) ?? true,
              cause.map({ $0.opensFrequency }) ?? true,
              Set(rescued).count == rescued.count, Set(heard).count == heard.count,
              heard.allSatisfy({ rescued.contains($0) || (phase == .escort && target == $0) }),
              (ending != nil) == (phase == .dawn) else { return false }
        let arrivals = rescued + (phase == .escort ? [target].compactMap { $0 } : [])
        guard arrivals.filter({ heard.contains($0) }) == heard else { return false }
        if let target {
            guard !rescued.contains(target) else { return false }
            return (walking && age < travelTicks) || (phase == .searching && age < Self.searchTicks)
        }
        switch phase {
        case .incoming: return rescued.isEmpty && elapsed == age && elapsed < Self.ringTicks
        case .home: return rescued.count < 3
        case .decision,.dawn: return rescued.count == 3
        default: return false
        }
    }
}

extension Calamity {
    var opensFrequency: Bool { self == .blackout || self == .runawayAI || self == .solar }
}

extension World {
    public var listening: LastLight? { lastLight?.connected == true ? lastLight : nil }
    public var nightMemory: LastLight? {
        guard let s = lastLight, !s.connected, s.ending != nil, s.origin?.epoch == epoch else { return nil }
        return s
    }
    /// Import v1.2 without creating an outage in a settlement that did
    /// not experience one. Unanswered invitations have no itinerary.
    mutating func migrateReceiver() throws {
        guard let story = lastLight else { return }
        guard story.origin == nil, story.valid(nextID:nextID),
              !story.connected || (disaster == nil && threat == nil) else { throw SaveFailure.invalid }
        if story.ending == nil && story.phase != .incoming {
            interruptedSearch = story
            interruptedSearch?.connected = false
        }
        lastLight = nil
    }

    private mutating func resumeRouteIfNeeded() {
        guard let route = interruptedSearch, listening?.phase == .home else { return }
        lastLight?.resumeRoute(route)
        interruptedSearch = nil
        logRadio("续上旧频率","守夜人翻出上次的搜救名单，接着走完剩下的路。",at:Self.stationTile)
    }

    public var nightWarning: Bool {
        guard let danger = threat else { return false }
        return !danger.sheltered && danger.kind.opensFrequency && danger.consequence != .extinction &&
            people.count >= 8 && (nightMemory == nil || danger.induced == true)
    }

    /// A preserved settlement can go dark at most once per epoch unless the
    /// player deliberately overloads the grid again. The disaster is never
    /// available as a chapter selector.
    mutating func beginNight(_ origin: Nightfall, cause: Calamity, event: Int) {
        guard origin.crew.count == 8, let scout = origin.names.first else { return }
        var rescue = LastLight(region:homeland,caller:scout,cause:cause,
                               tuning:interruptedSearch?.tuning ?? ((Int(seed%101)+tick%101)%101),origin:origin)
        rescue.previous = event
        lastLight = rescue
        logRadio("北门停电",origin.place+"的灯熄灭了。"+scout+"带着牧羊犬去找六位失联的邻居。",at:Self.stationTile)
    }

    /// The last photograph taken before the loss. Even after the journal
    /// drops that image, the surviving settlement remains the base layer.
    public func beforeNight(_ story: LastLight) -> World {
        if let origin = story.origin, let page = journal.last(where:{
            $0.id == origin.witness && $0.epoch == origin.epoch && $0.era == origin.prior
        }), captured(page) { return recalling(page) }
        return self
    }

    /// Used by the handbook, exports and isolated previews. A new value, never
    /// a command available on a live bay. The normal warning and damage apply.
    public static func nightPreview(seed: UInt64 = 79, homeland: Homeland? = nil, era: Era = .electric) -> World {
        var w = World.showcase(max(era,.electric),seed:seed,homeland:homeland)
        w.perform(Cast(.rain,tile:stationTile))
        w.perform(Cast(.bolt,tile:stationTile))
        for _ in 0..<CrisisClock.warning { w.step(crises:.usual) }
        return w
    }

    /// A movie re-enacts the recorded route with its original crew. It never
    /// advances or replaces the in-game settlement.
    public static func filmTown(_ signal: LastLight) -> World {
        var town = World.showcase(signal.origin?.prior ?? .electric,seed:signal.origin?.seed ?? 1206,
                                  route:signal.origin?.route ?? .fields,homeland:signal.region)
        town.lastLight = LastLight(region:signal.region,caller:signal.caller,cause:signal.cause,
                                   tuning:signal.tuning,origin:signal.origin)
        return town
    }

    @discardableResult public mutating func radio(_ order: RadioOrder) -> Bool {
        guard var story = listening, story.apply(order) else { return false }
        lastLight = story
        if case .answer = order { resumeRouteIfNeeded() }
        if case .finish = order { recordDawn(story) }
        return true
    }

    private mutating func logRadio(_ title: String, _ text: String, at tile: Int) {
        let id = record(.rescue,"余灯 · "+title,text,at:tile,cause:lastLight?.previous,capture:true)
        lastLight?.previous = id
    }

    private mutating func recordDawn(_ story: LastLight) {
        logRadio(story.title,story.detail+" 共有 \(story.atHome) 人回到北门，收听了 \(story.heard.count) 段留言。",at:Self.stationTile)
    }

    /// Finishing the search leaves the actual damage, households and generation
    /// intact. Either choice aids the same survivors when production restarts.
    private mutating func restoreDistricts(_ story: LastLight) {
        lastLight?.connected = false
        let reward: String
        if story.ending == .passage {
            let supply = people.count + 2*story.heard.count
            food = min(1_000_000_000,food+supply)
            reward = "渡船带来 \(supply) 份口粮，北门码头挂上了船旗。"
        } else {
            for i in tiles.indices where tiles[i].site == .home || i == Self.stationTile {
                tiles[i].shield = max(tiles[i].shield,Self.ticksPerDay)
            }
            reward = "河灯照亮了北门，车站和住宅得到一日庇护。"
        }
        if let origin = story.origin {
            for (role,id) in origin.crew.enumerated() where people.indices.contains(id) {
                people[id].lastEvent = role == 0 ? "带着牧羊犬把六位邻居接回北门。" :
                    (role == 7 ? "守住了北门避难所的电台。" : "停电那夜，跟着牧羊犬回到了北门。")
                people[id].x = Self.center(Self.stationTile)+Double(role-4)*0.003
                people[id].target = Self.center(people[id].home)
                people[id].lockUntil = tick + 12 + role*2
                people[id].job = .repair
            }
        }
        record(.rescue,"北门复明 · " + (story.ending?.rawValue ?? "重建"),reward+" 居民开始修复"+title+"的街区。",
               at:Self.stationTile,cause:story.previous,capture:true)
    }

    /// This is a crisis phase of the real world clock. It suspends production,
    /// weather changes and further attacks while people are away from their jobs.
    public mutating func stepRadio() {
        guard let prior = listening, !prior.paused else { return }
        tick += 1
        lastLight?.step()
        if prior.phase == .incoming { resumeRouteIfNeeded() }
        guard let scene = listening else { return }
        if scene.restoreAge >= LastLight.restoreTicks {
            restoreDistricts(scene)
            return
        }
        if scene.phase == .escort, prior.phase == .searching, let site = scene.target {
            let response = scene.heard.contains(site) ? site.reply+" "+scene.caller+"收到了"+site.gift+"。" : site.whisper+" "+scene.detail
            logRadio(site.rawValue,scene.names(at:site)+"　"+response,at:Self.tile(at:LastLight.bank(Double(site.position))))
        }
        if scene.phase == .dawn, prior.phase == .decision { recordDawn(scene) }
    }
}
