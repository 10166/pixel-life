/// A call from another version of this river, three years after the lights
/// went out. Only this clock runs while the player is listening. Coordinates
/// are positions along the line, independent of window and Dock dimensions.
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
        case .relay: "「喂？真的有人听见了？我已经讲了一千零九十六次晚安。」"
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
    case connect, answer, dismiss, disconnect, depart(Refuge), tune(Int), finish(SafeHaven)
    case pause, speed, automatic, restart
}

public struct LastLight: Codable, Equatable, Sendable {
    public enum Phase: String, Codable, Sendable {
        case incoming, home, outbound, searching, escort, decision, dawn
    }
    public static let length = 1_248
    public static let shelter = 545
    public static let searchTicks = 175
    public static let restTicks = 65
    public static let ringTicks = 45
    public let region: Homeland
    public let caller: String
    public let cause: Calamity?
    public let tuning: Int
    public private(set) var connected = false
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

    init(region: Homeland, caller: String, cause: Calamity?, tuning: Int) {
        self.region = region
        self.caller = caller
        self.cause = cause
        self.tuning = tuning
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
        case .incoming: cause.map { $0.rawValue+"后的求救声" } ?? "第七频段传来求救声"
        case .home: rescued.isEmpty ? "在北门集合" : "避难所亮起了灯"
        case .outbound: "前往"+(target?.rawValue ?? "")
        case .searching: (target?.rawValue ?? "")+"的回声"
        case .escort: "带 \(target?.group ?? 0) 人回家"
        case .decision: "天亮前的最后一度电"
        case .dawn: ending?.title ?? ""
        }
    }
    public var detail: String {
        switch phase {
        case .incoming: "「有人听得见吗？北门断电第 1,096 天。三处地方还有人在等。请带上那只狗。」"
        case .home: rescued.last.map { "从"+$0.rawValue+"回来的居民，正把湿漉漉的鞋子摆在炉边。" } ??
            caller+"拧亮手电。选一处去找人，也可以让队伍自己探路。"
        case .outbound: target?.whisper ?? ""
        case .searching: "把指针移进亮区，听一段留言。即使错过，牧羊犬也能找到人。"
        case .escort: target.map { heard.contains($0) ? $0.reply : "狗从积水里绕了回来。顺着它的脚印，一行人穿过雨幕。" } ?? ""
        case .decision: "人都到齐了。蓄电池还能支撑一次呼叫，让河对岸或海上的人也看见我们。"
        case .dawn: ending?.story ?? ""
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

    fileprivate mutating func apply(_ order: RadioOrder) -> Bool {
        if case .connect = order {
            guard !connected else { return false }
            connected = true
            return true
        }
        guard connected else { return false }
        switch order {
        case .connect,.dismiss: return false
        case .answer:
            guard phase == .incoming else { return false }
            enter(.home)
        case .disconnect: connected = false
        case .pause: paused.toggle()
        case .speed: fast.toggle()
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
        case .restart:
            guard phase == .dawn else { return false }
            self = LastLight(region:region,caller:caller,cause:cause,tuning:(tuning+47)%101)
            connected = true
            enter(.home)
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
        case .decision,.dawn: break
        }
    }

    func valid(nextID: Int) -> Bool {
        guard (0...100).contains(tuning), !caller.isEmpty, caller.count <= 64,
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
    public var canListen: Bool { disaster == nil && threat == nil && listening == nil }
    public var incomingCall: Bool {
        lastLight?.phase == .incoming && lastLight?.cause != nil &&
        lastLight?.previous == nil && listening == nil
    }
    public var radioTitle: String {
        if listening != nil { return "末日 · 余灯" }
        if incomingCall { return "接听末日来电" }
        return lastLight == nil ? "末日来电" : "继续末日 · 余灯"
    }
    mutating func intercept(_ cause: Calamity?) {
        guard lastLight == nil else { return }
        let scout = people.first { !$0.child }?.name ?? "阿弥"
        lastLight = LastLight(region:homeland,caller:scout,cause:cause,tuning:Int(seed%101))
    }

    /// A received call is optional. Inviting the player never interrupts a
    /// warning, spends resources, or rolls the civilization's dice.
    @discardableResult public mutating func radio(_ order: RadioOrder) -> Bool {
        if case .dismiss = order {
            // Only decline a fresh invitation. A started rescue is never
            // discarded, even when we hang up during the first message.
            guard incomingCall else { return false }
            lastLight = nil
            return true
        }
        if case .connect = order {
            guard canListen else { return false }
            intercept(nil)
        }
        guard var story = lastLight, story.apply(order) else { return false }
        lastLight = story
        if case .finish = order {
            logRadio(story.title,story.detail+" 共有 \(story.atHome) 人回到北门，收听了 \(story.heard.count) 段留言。",at:Self.stationTile)
        } else if case .restart = order {
            logRadio("再次接通","旧电台里传来另一个清晨的雨声。",at:Self.stationTile)
        } else if case .connect = order, story.previous == nil {
            let opening = story.cause.map { $0.rawValue+"过后，" } ?? ""
            logRadio("末日来电",opening+"断电第 1,096 天。"+story.caller+"带着牧羊犬走进雨里，寻找失联的居民。",at:Self.stationTile)
        }
        return true
    }

    private mutating func logRadio(_ title: String, _ text: String, at tile: Int) {
        let id = record(.rescue,"余灯 · "+title,text,at:tile,cause:lastLight?.previous,capture:true)
        lastLight?.previous = id
    }

    public mutating func stepRadio() {
        guard let prior = listening, !prior.paused else { return }
        lastLight?.step()
        guard let scene = lastLight, prior.phase != scene.phase else { return }
        if scene.phase == .escort, let site = scene.target {
            let heard = scene.heard.contains(site)
            logRadio(site.rawValue, heard ? site.reply+" "+scene.caller+"收到了"+site.gift+"。" : site.whisper+" "+scene.detail,
                     at:Self.tile(at:Double(site.position)/Double(LastLight.length)))
        }
    }
}
