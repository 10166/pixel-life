import WorldCore

public enum Structure: String, CaseIterable, Sendable {
    case tent, hearth, hide
    case hut, yurt, granary, woolDepot, market, mill, furrow, corral, jetty
    case court, longhouse, gate, council, belfry, waterwheel, terrace, stonePier, watchtower
    case canalLoft, lodge, terraceHouse, archStation, waterTank, works, crane, allotment, coalQuay, beacon
    case gardenFlats, twins, apartments, northStation, offices, sorting, turbine, greenhouse, ferryStop, airport
    case biosphere, sunSpire, habitat, airlock, skywalk, cleanRoom, solarArray, dish, hydroponics, shuttle, gantry

    public var era: Era {
        switch self {
        case .tent, .hearth, .hide: .camp
        case .hut, .yurt, .granary, .woolDepot, .market, .mill, .furrow, .corral, .jetty: .village
        case .court, .longhouse, .gate, .council, .belfry, .waterwheel, .terrace, .stonePier, .watchtower: .kingdom
        case .canalLoft, .lodge, .terraceHouse, .archStation, .waterTank, .works, .crane, .allotment, .coalQuay, .beacon: .steam
        case .gardenFlats, .twins, .apartments, .northStation, .offices, .sorting, .turbine, .greenhouse, .ferryStop, .airport: .electric
        case .biosphere, .sunSpire, .habitat, .airlock, .skywalk, .cleanRoom, .solarArray, .dish, .hydroponics, .shuttle, .gantry: .orbital
        }
    }

    public static func resolve(_ tile: Tile, era: Era, route: Route, land: Riverbank = .flowers) -> Structure? {
        guard let role = tile.site else { return nil }
        if role == .home, tile.id == 10 || tile.id == 15,
           let building = neighbourhood(era:era,land:land) { return building }
        let herders = route == .pasture
        switch era {
        case .camp:
            switch role {
            case .home: return .tent
            case .landmark: return .hearth
            default: return nil
            }
        case .village:
            switch role {
            case .home: return herders ? .yurt : .hut
            case .landmark: return herders ? .woolDepot : .granary
            case .industry: return .mill
            case .exchange: return .market
            case .farm: return herders ? .corral : .furrow
            case .dock: return .jetty
            case .lookout: return nil
            }
        case .kingdom:
            switch role {
            case .home: return herders ? .longhouse : .court
            case .landmark: return herders ? .council : .gate
            case .industry: return .waterwheel
            case .exchange: return .belfry
            case .farm: return .terrace
            case .dock: return .stonePier
            case .lookout: return .watchtower
            }
        case .steam:
            switch role {
            case .home: return .terraceHouse
            case .landmark: return .archStation
            case .exchange: return .waterTank
            case .industry: return tile.id == 17 ? .works : .crane
            case .farm: return .allotment
            case .dock: return .coalQuay
            case .lookout: return .beacon
            }
        case .electric:
            switch role {
            case .home: return .apartments
            case .landmark: return .northStation
            case .exchange: return .offices
            case .industry: return tile.id == 17 ? .sorting : .turbine
            case .farm: return .greenhouse
            case .dock: return .ferryStop
            case .lookout: return .airport
            }
        case .orbital:
            switch role {
            case .home: return .habitat
            case .landmark: return .airlock
            case .exchange: return .skywalk
            case .industry: return tile.id == 17 ? .cleanRoom : .solarArray
            case .farm: return .hydroponics
            case .dock: return tile.id == World.launchTile ? .gantry : .shuttle
            case .lookout: return .dish
            }
        }
    }

    public func sprite(variant: Int = 0, phase: Int = 0, launched: Bool = false, assembly: Double = 1,
                       stop: StationStop? = nil, localHour: Double? = nil, homeland: Homeland? = nil) -> Raster {
        var r = Raster(width: 72, height: 35)
        let v = variant & 3
        if let homeland, r.localStructure(self,region:homeland,style:v,phase:phase,hour:localHour) { return r }
        switch self {
        case .tent: r.tent(at: 35, v, phase)
        case .hide: r.hide(at: 36)
        case .hearth: r.hearth(at: 36, phase)
        case .hut: r.hut(at: 36, v)
        case .yurt: r.yurt(at: 36, v)
        case .granary: r.granary(at: 36, phase)
        case .woolDepot: r.woolDepot(at:36,phase)
        case .market: r.market(at: 36, phase)
        case .mill: r.mill(at: 36, phase)
        case .jetty: r.jetty(at: 36)
        case .furrow, .corral, .terrace, .allotment, .greenhouse, .hydroponics:
            r.agriculture(at: 36, style: self, phase)
        case .court: r.court(at: 36, v)
        case .longhouse: r.longhouse(at:36,v)
        case .council: r.council(at:36,phase)
        case .gate: r.gate(at: 36, phase)
        case .belfry: r.belfry(at: 36, phase)
        case .waterwheel: r.waterwheel(at: 36, phase)
        case .stonePier: r.stonePier(at: 36)
        case .watchtower: r.watchtower(at: 36, phase)
        case .canalLoft: r.canalLoft(36,v,phase:phase)
        case .lodge: r.lodge(36,v,phase:phase)
        case .gardenFlats: r.gardenFlats(36,v,phase:phase)
        case .twins: r.twins(36,v,phase:phase)
        case .biosphere: r.biosphere(36,v,phase:phase)
        case .sunSpire: r.sunSpire(36,v,phase:phase)
        case .terraceHouse: r.rowhouse(at: 36, v)
        case .archStation: r.archStation(at:36,phase,hour:localHour)
        case .waterTank: r.waterTank(at: 36)
        case .works: r.works(at: 36, phase)
        case .crane: r.crane(at: 36, phase)
        case .coalQuay: r.coalQuay(at: 36)
        case .beacon: r.beacon(at: 36, phase)
        case .apartments: r.apartment(at: 36, v)
        case .northStation: r.northStation(at: 36, phase)
        case .offices: r.offices(at: 36, phase)
        case .sorting: r.sorting(at: 36, phase)
        case .turbine: r.turbine(at: 36, phase)
        case .ferryStop: r.ferryStop(at: 36, phase)
        case .airport: r.airport(at: 36, phase)
        case .habitat: r.habitat(at:36,v,region:homeland ?? .jiangnan,phase:phase)
        case .airlock: r.airlock(at:36,region:homeland ?? .jiangnan,phase:phase,opening:stop?.opening ?? 0)
        case .skywalk: r.skywalk(at: 36, phase)
        case .cleanRoom: r.cleanRoom(at: 36, phase)
        case .solarArray: r.solarArray(at:36,phase)
        case .dish: r.dish(at: 36, phase, v)
        case .shuttle: r.shuttle(at: 36, phase)
        case .gantry: r.gantry(at:36,phase,launched:launched,assembly:assembly)
        }
        return r
    }
}

extension Structure {
    public var label: String {
        switch self {
        case .tent: "牧人帐篷"
        case .hide: "兽皮棚"
        case .hearth: "篝火圈"
        case .hut: "茅草屋"
        case .yurt: "毡房"
        case .granary: "公共谷仓"
        case .woolDepot: "羊毛集散棚"
        case .market: "河湾集市"
        case .mill: "风车磨坊"
        case .furrow: "蓝麦田"
        case .corral: "羊圈"
        case .jetty: "木栈桥"
        case .court: "瓦屋院落"
        case .longhouse: "部族长屋"
        case .gate: "城门楼"
        case .council: "议事大帐"
        case .belfry: "城钟楼"
        case .waterwheel: "水轮工坊"
        case .terrace: "梯田"
        case .stonePier: "石砌码头"
        case .watchtower: "望楼"
        case .canalLoft: "河畔砖楼"
        case .lodge: "阁楼宿舍"
        case .terraceHouse: "工人排屋"
        case .archStation: "拱顶车站"
        case .waterTank: "机车水塔"
        case .works: "蒸汽工厂"
        case .crane: "蒸汽吊机"
        case .allotment: "菜圃"
        case .coalQuay: "煤运码头"
        case .beacon: "灯塔"
        case .gardenFlats: "花园公寓"
        case .twins: "连廊双塔"
        case .apartments: "公寓楼"
        case .northStation: "高铁站"
        case .offices: "玻璃写字楼"
        case .sorting: "分拣中心"
        case .turbine: "风力发电机"
        case .greenhouse: "玻璃温室"
        case .ferryStop: "电动渡口"
        case .airport: "机场塔台"
        case .biosphere: "生态穹顶"
        case .sunSpire: "光翼居住舱"
        case .habitat: "模块住宅"
        case .airlock: "磁悬浮接驳站"
        case .skywalk: "空中连廊"
        case .cleanRoom: "装配大厅"
        case .solarArray: "追光阵列"
        case .dish: "射电望远镜"
        case .hydroponics: "水培农场"
        case .shuttle: "接驳港"
        case .gantry: "发射架"
        }
    }
}
