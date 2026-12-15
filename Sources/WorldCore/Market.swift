import Foundation

/// A second livelihood supplements the one that founded the town. The trade
/// takes real surplus labour to establish, so a shower never awards a technology.
public struct Market: Codable, Equatable, Sendable {
    public let tile: Int
    public let startDay: Int
    public let rain: Int
    public private(set) var work = 0
    public private(set) var opening: Int?
    public private(set) var openDay: Int?
    public private(set) var trades = 0

    public var open: Bool { openDay != nil }
    public var growsWheat: Bool { tile == 9 }
    public var stall: String { growsWheat ? "蓝麦圃" : "羊毛棚" }
    public var goods: String { growsWheat ? "蓝麦" : "羊毛" }
    public var counterpart: String { growsWheat ? "羊毛" : "蓝麦" }

    public func trading(on day: Int) -> Bool {
        guard let opened = openDay else { return false }
        return day >= opened && (day-opened)%6 == 0
    }

    public func untilTrade(day: Int) -> Int? {
        guard let opened = openDay, day >= opened else { return nil }
        return (6-(day-opened)%6)%6
    }

    var valid: Bool {
        let bound = 1...1_000_000_000_000
        guard tile == 2 || tile == 9, bound.contains(startDay), bound.contains(rain),
              (0...2).contains(work), (0...1_000_000_000_000).contains(trades) else { return false }
        if let openDay, let opening {
            return work == 2 && openDay > startDay && bound.contains(openDay) &&
                   bound.contains(opening) && opening > rain && trades > 0
        }
        return openDay == nil && opening == nil && work < 2 && trades == 0
    }

    init(_ tile: Int, day: Int, rain: Int) {
        self.tile = tile
        startDay = day
        self.rain = rain
    }

    fileprivate mutating func build(on day: Int, event: Int) {
        work += 1
        if work == 2 {
            opening = event
            openDay = day
            trades = 1
        }
    }

    fileprivate mutating func exchange() { trades += 1 }
}

extension World {
    public var marketSite: Int? {
        guard disaster == nil else { return nil }
        switch route {
        case .pasture: return 9
        case .fields: return 2
        case .undecided: return nil
        }
    }

    public var marketHint: String {
        guard let site = marketSite else {
            return disaster == nil ? "等牧人和农人选好去处。" : "等待新居民。"
        }
        let plot = tiles[site]
        guard let market = economy.market else {
            return "在" + plot.name + "聚雨，" + (site == 9 ? "试种蓝麦。" : "试养一群羊。")
        }
        if let next = market.untilTrade(day:day) {
            if next == 0 { return "今天开市，" + market.goods + "换" + market.counterpart + "。商队捎来了两份口粮。" }
            return "\(next) 日后开市，" + market.goods + "换" + market.counterpart + "。"
        }
        if era == .camp { return "等营地安顿下来，大家就来搭" + market.stall + "。" }
        if plot.fire > 0 { return "先灭火，才能继续搭" + market.stall + "。" }
        if plot.vegetation < 20 { return "等草木长回来。生长术也能帮忙。" }
        if food < people.count*2 { return "等口粮够吃两天，再继续备料。" }
        return "备料还缺 \(2-market.work) 份工时，等有人手就开工。"
    }

    /// Called immediately before recording this rain so the photograph and
    /// the chronicle agree, even across an immediate save and restore.
    mutating func inviteTrade(_ cast: Cast) -> String {
        guard let site = marketSite, economy.market == nil,
              cast.range.contains(site) || (site == 9 && cast.range.contains(8)) else { return "" }
        let market = Market(site,day:day,rain:nextID+1)
        economy.market = market
        if market.growsWheat {
            tiles[site].moisture = max(tiles[site].moisture,tiles[8].moisture/2)
            return "牧人留下一把蓝麦种子，想在" + tiles[site].name + "试种。"
        }
        return "农人在" + tiles[site].name + "围起了一小片草坡，准备养羊。"
    }

    /// Returns true on a delivery day. Building happens gradually, can be
    /// interrupted by a fire, and competes for the same workers as research.
    mutating func tradeDay(available: inout Int) -> Bool {
        guard var market = economy.market, market.tile == marketSite, era != .camp else { return false }
        let tile = tiles[market.tile]
        if market.open {
            // Stored goods cover a bad day after the stall has opened.
            guard market.trading(on:day) else { return false }
            market.exchange()
            economy.market = market
            return true
        }
        guard tile.fire == 0 && tile.vegetation >= 20 &&
              food >= people.count*2 && available > 1 && day > market.startDay else { return false }
        available -= 1
        market.build(on:day,event:nextID+1)
        economy.market = market
        guard market.open else { return false }
        let who = people.first(where:{ $0.skill == .carry && !$0.child })?.name ?? "商队"
        let text = market.growsWheat ?
            who + "把自家收的蓝麦捎到渡口，换回一卷羊毛。老牧人头一次吃到自己种的麦饼。" :
            who + "把第一捆羊毛送过桥，带了一袋麦子回来。姑娘们把剩下的毛线编成了穗子。"
        record(.settlement,tile.name + "开了" + market.stall,text + "从此每六日开一次市。",
               at:tile.id,cause:market.rain,capture:true)
        return true
    }

    public func trader(_ person: Resident) -> Bool {
        guard let market = economy.market, market.trading(on:day) else { return false }
        return person.id == 2 && person.job == .carry &&
               [World.fordTile,market.tile].contains(World.tile(at:person.target))
    }
}

