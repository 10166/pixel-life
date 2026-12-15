/// Regional craft, independent of subsistence, technology and resident ancestry.
/// All regions have the same opportunities. Their architecture and customs differ.
public enum Homeland: String, Codable, Sendable, CaseIterable, Identifiable {
    case jiangnan, setouchi, pacific
    public var id: Self { self }
    public var name: String {
        switch self {
        case .jiangnan: "中国 · 江南"
        case .setouchi: "日本 · 濑户内"
        case .pacific: "美国 · 太平洋岸"
        }
    }
    public var locality: String {
        switch self {
        case .jiangnan: "江南"
        case .setouchi: "濑户内"
        case .pacific: "太平洋岸"
        }
    }
    public var signature: String {
        switch self {
        case .jiangnan: "白墙黛瓦，石拱桥下有一盏河灯。"
        case .setouchi: "木格町屋，海风吹起屋檐下的鲤鱼旗。"
        case .pacific: "杉木长廊，橙红的桥跨过入海口。"
        }
    }
    public func landmark(in era: Era) -> String {
        switch self {
        case .jiangnan: ["乌篷小营","水巷粮仓","临河城楼","江畔钟站","白帆车站","云环空港"][era.rawValue]
        case .setouchi: ["海风棚","海岛米仓","白壁城","木造驿舍","海燕车站","潮汐空港"][era.rawValue]
        case .pacific: ["杉林营地","红谷仓","海湾会堂","砖墙总站","海岸总站","极光空港"][era.rawValue]
        }
    }

    /// Each group of three epochs gets a seeded itinerary. No consecutive
    /// repeats, including at the wrap. No mutable simulation random number used.
    public static func chosen(seed: UInt64, epoch: Int) -> Self {
        var draw = Dice(seed:seed ^ 0x7E1D_2B50_15A0_A0B1)
        let start = draw.pick(3), direction = 1+draw.pick(2)
        return allCases[(start+max(0,epoch-1)%3*direction)%3]
    }
}

extension World {
    public var homeland: Homeland { fixedHomeland ?? Homeland.chosen(seed:seed,epoch:epoch) }

    /// Choosing a craft tradition never rewrites an existing memory.
    public mutating func chooseHomeland(_ selection: Homeland?) {
        guard listening == nil, disaster == nil, fixedHomeland != selection else { return }
        let before = homeland
        fixedHomeland = selection
        guard before != homeland else { return }
        record(.tradition,"新的屋檐 · "+homeland.locality,homeland.signature,
               at:era == .camp ? economy.campTile : Self.stationTile,capture:true)
    }
}

extension Homeland {
    public var gathering: String {
        switch self {
        case .jiangnan: "放河灯"
        case .setouchi: "升风鲤"
        case .pacific: "赛小帆"
        }
    }
    public var symbol: String {
        switch self {
        case .jiangnan: "flame"
        case .setouchi: "fish"
        case .pacific: "sailboat"
        }
    }
    public var gatheringPlace: Int {
        switch self {
        case .jiangnan: World.fordTile
        case .setouchi: 4
        case .pacific: 22
        }
    }
    public var evening: Bool { self == .jiangnan }
    public var gatheringStory: String {
        switch self {
        case .jiangnan: "一家人把愿望折进莲花灯，等灯漂过浅滩，才把手里的下一盏放进水里。"
        case .setouchi: "孩子们拎来三尾布鲤。等风吹满最后一尾，海岸就像多了一条会游动的河。"
        case .pacific: "居民拿漂木削成小船，用碎布缝出彩帆。今天谁的帆会先越过海湾的浮标？"
        }
    }
}

extension World {
    /// All three traditions are available even in camp. The annual gathering
    /// and a player's repeated invitation share one memory per day and shore.
    @discardableResult public mutating func gatherAtHome() -> Entry? {
        guard listening == nil, disaster == nil, threat == nil, !people.isEmpty else { return nil }
        if let previous = journal.last(where: {
            $0.ceremony == .homecoming && $0.homeland == homeland &&
            $0.epoch == epoch && $0.day == day && $0.era == era
        }) { return previous }
        let craft = homeland
        record(.festival,craft.locality+" · "+craft.gathering,craft.gatheringStory,
               at:craft.gatheringPlace,capture:true,ceremony:.homecoming)
        return journal.last
    }
}
