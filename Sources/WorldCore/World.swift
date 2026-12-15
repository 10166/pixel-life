import Foundation

public enum Era: Int, Codable, Sendable, CaseIterable, Identifiable, Comparable {
    case camp, village, kingdom, steam, electric, orbital
    public var id: Int { rawValue }
    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    public var title: String {
        ["游牧营地", "农耕聚落", "封建王朝", "蒸汽时代", "电气都市", "航天时代"][rawValue]
    }
    public func title(for route: Route?) -> String {
        switch (self,route) {
        case (.village,.pasture): "游牧部族"
        case (.kingdom,.pasture): "部族联盟"
        default: title
        }
    }
    public var vehicle: String {
        ["驮马", "木轮牛车", "驿骑", "蒸汽机车", "高速动车", "磁悬浮快线"][rawValue]
    }
    public var landmark: String {
        ["篝火圈", "公共谷仓", "北门钟楼", "北门火车站", "北门高铁站", "北门接驳站"][rawValue]
    }
    public var trade: String {
        ["打包行囊", "修渠插秧", "交接信袋", "搬运煤块", "分拣包裹", "检查接口"][rawValue]
    }
}

public enum Route: String, Codable, Sendable, CaseIterable {
    case undecided = "逐水草", fields = "沿河耕作", pasture = "四季换牧"
}

public enum Weather: String, Codable, Sendable, CaseIterable {
    case clear = "晴", wind = "风", rain = "雨", snow = "雪", storm = "雷雨", mist = "雾"
    public var isWet: Bool { self == .rain || self == .storm }
    public var symbol: String {
        switch self {
        case .clear: "sun.max"
        case .wind: "wind"
        case .rain: "cloud.rain"
        case .snow: "cloud.snow"
        case .storm: "cloud.bolt.rain"
        case .mist: "cloud.fog"
        }
    }
}

public struct Light: Sendable, Equatable {
    public let hour: Double
    public let sun: Double
    public let moon: Double
    public static func wrap(_ value: Double) -> Double { value - floor(value) }

    public init(hour: Double) {
        self.hour = Self.wrap(hour / 24) * 24
        sun = self.hour / 24
        moon = Self.wrap(sun + 0.5)
    }

    public func local(at x: Double) -> Double { Self.wrap(sun + 0.5 - x) * 24 }
    public func daylight(at x: Double) -> Double {
        min(1, max(0, 0.5 + (6 - abs(local(at: x) - 12)) / 3.5))
    }
}

/// SplitMix64. Its single word of state travels with the saved world.
public struct Dice: RandomNumberGenerator, Codable, Sendable, Equatable {
    public private(set) var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var n = state
        n = (n ^ (n >> 30)) &* 0xBF58476D1CE4E5B9
        n = (n ^ (n >> 27)) &* 0x94D049BB133111EB
        return n ^ (n >> 31)
    }
    public mutating func pick(_ n: Int) -> Int { Int(next() % UInt64(n)) }
}

public enum Ground: String, Codable, Sendable {
    case pasture = "草坡", forest = "林地", field = "田野", river = "河湾"
    case town = "城心", yard = "工坊", shore = "海岸", sea = "外海"
    public var water: Bool { self == .river || self == .sea }
}

public enum Purpose: String, Codable, Sendable, CaseIterable {
    case home, landmark, industry, exchange, lookout, farm, dock
}

public struct Tile: Codable, Sendable, Identifiable, Equatable {
    public let id: Int
    public let ground: Ground
    public var altitude: Int
    public var moisture: Int
    public var fertility: Int
    public var vegetation: Int
    public var site: Purpose?
    public var rain = 0
    public var fire = 0
    public var shield = 0
    public var crater = 0
    public var miracle = ""
    public var repeats = 0
    public var memory = ""

    public var name: String {
        if !memory.isEmpty { return memory }
        return ["西风口","苜蓿坡","牧歌谷","老榆树","鸢尾林","浅滩","苇湾","东渡口",
                "蓝麦田","抬水渠","白尾巷","谷仓街","铜铃里","河灯坊","北门","石阶街",
                "盐路","工匠街","东郊","回声丘","望海坡","七星台","灯塔湾","鲸歌海"][id]
    }
    public var position: Double { (Double(id) + 0.5) / 24 }

    init(_ id: Int, dice: inout Dice) {
        self.id = id
        ground = switch id {
        case 0...2: .pasture
        case 3...4: .forest
        case 5, 7...9: .field
        case 6: .river
        case 10...15: .town
        case 16...19: .yard
        case 20...21: .shore
        default: .sea
        }
        altitude = ground.water ? 0 : ((id == 1 || id == 19) ? 3 : 1)
        moisture = ground.water ? 100 : ((5...9).contains(id) ? 61 : 31) + dice.pick(24)
        fertility = 48 + dice.pick(45)
        vegetation = 56 + dice.pick(40)
    }
}

public enum Job: String, Codable, Sendable {
    case food = "采集口粮", sheep = "照看羊群", build = "修建房屋", learn = "推演新技艺"
    case watch = "值守", work = "劳作", carry = "运送物资", hide = "避险", repair = "修缮",
         play = "追逐萤火", observe = "仰望天空"
}

public struct Resident: Codable, Sendable, Identifiable, Equatable {
    public let id: Int
    public var name: String
    public var home: Int
    public var skill: Job
    public var job: Job
    public var x: Double
    public var target: Double
    public var lockUntil: Int = 0
    public var habit: String
    public var lastEvent = ""
    public var child: Bool
    public internal(set) var family: Household?
    public var friend: Int
    public var facingRight = true
    public var distance = 0.0
    public var walking: Bool { abs(target - x) > 0.00001 }

    init(_ id: Int, home: Int, x: Double, name: String) {
        self.id = id
        self.x = x
        self.home = home
        self.name = name
        skill = [Job.sheep, .food, .carry, .watch, .build, .learn, .work][id % 7]
        job = skill
        target = id.isMultiple(of: 2) ? x + 0.042 : x - 0.035
        habit = ["喜欢数羊", "爱收集蓝麦", "总会等最后一人过桥", "爱听风声", "习惯沿河散步", "会替星星取名", "总把东西分成两份"][id % 7]
        child = id % 11 == 5
        family = Household(id,child:child)
        friend = id.isMultiple(of: 2) ? id + 1 : id - 1
    }
}

public struct World: Codable, Sendable, Equatable {
    public static let ticksPerDay = 450
    public let seed: UInt64
    public internal(set) var dice: Dice
    public internal(set) var tick = 0
    public internal(set) var epoch = 1
    public internal(set) var dawn = 0
    public internal(set) var era: Era = .camp
    public internal(set) var fixedHomeland: Homeland?
    public internal(set) var route: Route = .undecided
    public internal(set) var food = 18
    public internal(set) var tiles: [Tile]
    public internal(set) var people: [Resident]
    public internal(set) var weather: Weather = .clear
    public internal(set) var economy = Economy()
    public internal(set) var flock = [Sheep(id: 0, x: 0.319), Sheep(id: 1, x: 0.327)]
    public internal(set) var dog: Sheepdog?
    public internal(set) var satellites: [Int] = []
    public internal(set) var firstSignalWind: Bool?
    public internal(set) var relic: Relic?
    var finds: [Find]?
    public internal(set) var disaster: Disaster?
    var crisis: CrisisClock?
    public internal(set) var crisisTrace: CrisisTrace?
    public internal(set) var lastLight: LastLight?
    // A v1.2 itinerary has no corresponding town. Reuse it once, only
    // after the new simulation has actually suffered a blackout.
    public internal(set) var interruptedSearch: LastLight?
    public internal(set) var journal: [Entry] = []
    public internal(set) var memories: [Memory] = []
    public internal(set) var nextID = 0
    public internal(set) var localLegend = 1
    public internal(set) var alternateBell = false
    public internal(set) var alternateLegend = false
    public internal(set) var ribbon = false
    public internal(set) var windTicks = 0
    public internal(set) var windDirection = 1
    public internal(set) var launchReady = false
    public internal(set) var hasLaunched = false
    public internal(set) var simulatedWeather: Weather = .mist
    public internal(set) var weatherUntilDay = 2
    public internal(set) var prediction: Forecast?
    public var day: Int { (tick - dawn) / Self.ticksPerDay + 1 }

    public init(seed: UInt64 = 1206, homeland: Homeland? = nil) {
        self.seed = seed
        fixedHomeland = homeland
        var rng = Dice(seed: seed)
        tiles = (0..<24).map { Tile($0, dice: &rng) }
        tiles[7].site = .home
        tiles[8].site = .landmark
        people = ["阿弥","阿禾","林岚","青苇","乔木","小满"].enumerated().map {
            Resident($0.offset, home: 7, x: [0.315, 0.296, 0.345, 0.366, 0.356, 0.331][$0.offset], name: $0.element)
        }
        localLegend = 1 + rng.pick(11)
        alternateLegend = localLegend == 10
        dice = rng
        weather = .mist
        callDog()
        let event = record(.origin, "六个人，两只羊", "河边升起第一缕炊烟。阿弥放下行囊，决定在这里住一晚。", at: 7, capture: true)
        tellTales(cause: event)
    }

    public static func tile(at x: Double) -> Int { min(23, max(0, Int(x * 24))) }
}
