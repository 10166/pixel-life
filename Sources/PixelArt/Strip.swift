import Foundation
import WorldCore

/// The ground is always 40 art pixels high. Screen points determine the extent,
/// never the width of a vehicle, house, or single character.
public struct Viewport: Equatable, Sendable {
    public let width: Int
    public let band: Int
    public let sky: Int
    public var height: Int { band + sky }
    public init(artWidth: Int, sky: Int) {
        self.width = max(320,artWidth)
        self.sky = max(0,sky)
        band = 40
    }
    public init(width: Double, band: Int) {
        self.width = max(320, Int((width * 40 / Double(band)).rounded()))
        self.band = 40
        sky = Int((14 * 40.0 / Double(band)).rounded())
    }
}

public struct SceneInput: Sendable {
    public var radioFraction = 0.0
    public var time: Double
    public var light: Light
    public var showSun = true
    public var showMoon = true
    public var weather: Weather?
    public var vehicle: Double?
    public var launch = false
    public var renewal: Renewal?
    public var spells: [SpellEcho] = []
    public var bell: BellPulse?
    public var ceremony: CeremonyFrame?
    public var vignette: Vignette?
    public var playback: Playback?
    public var calamity: CalamityFrame?
    public var hover: Double?
    public var wake: PointerWake?
    public var resident: Int?
    public var animal: PastureAnimal?
    public var street: StreetLayout?
    public var load: Double = 0
    public var beat: Double = 0
    public var music: Concert?
    public var chorus = false
    public var meeting: MeetingFrame?
    var witness: Witness?
    public var wind: Int = 0
    public var rainShadows: [ClosedRange<Double>] = []
    public var reduced = false
    public var closeUp = false
    var columns: Range<Int>?
    public var uniformNoon = false
    public var groundOnly = false
    public var highlight: ClosedRange<Double>?
    public var highlightColor: Ink = 0xffd365
    public var charge: Double = 0
    public var stroke: [TracePoint] = []
    public var stardust: (x: Double, age: Double)?
    public var flash: Double?
    public var trainTime: Double?
    public init(time: Double = 0, light: Light = .init(hour: 12)) {
        self.time = time
        self.light = light
    }
}

struct SiteKey: Equatable {
    var site: Purpose?
    var growth: Int
    var altitude: Int
    var crater: Int
    var hasStall: Bool
}

struct BackdropKey: Equatable {
    var seed: UInt64
    var view: Viewport
    var era: Era
    var network: Era
    var route: Route
    var season: Int
    var weather: Weather
    var hour: Int
    var noon: Bool
    var groundOnly: Bool
    var sites: [SiteKey]
}

public struct Strip {
    private var key: BackdropKey?
    private var plate: Raster?
    private var crossing: Raster.Overlay?
    private var landInk, trackInk: Raster.Overlay?
    private var houses = HouseCache()
    private var radio = LastLightStrip()
    private let reuseScenery: Bool

    /// Disable reuse to compare the same exposure with direct compositing.
    public init(reuseScenery: Bool = true) { self.reuseScenery = reuseScenery }

    public mutating func paint(_ world: World, in view: Viewport, light: Light, time: Double) -> Raster {
        paint(world, in: view, input: SceneInput(time: time, light: light))
    }

    public mutating func paint(_ world: World, in view: Viewport, input s: SceneInput) -> Raster {
        if let signal = world.listening { return radio.paint(signal,world:world,view:view,input:s) }
        let image = paintTown(world,in:view,input:s)
        radio.remember(image,town:world)
        return image
    }

    mutating func paintTown(_ world: World, in view: Viewport, input s: SceneInput, vacant: Bool = false) -> Raster {
        let weather = s.weather ?? world.weather
        let season = weather == .snow ? 3 : (world.day - 1) / 24 % 4
        let renewal = s.renewal.flatMap { $0.valid(for:world) && !s.reduced ? $0 : nil }
        let network = renewal.flatMap { $0.oldNetwork ? $0.previous : nil } ?? world
        let scheduled = Rail(era:network.era)
        let travel = s.trainTime ?? (s.time + (scheduled?.drivingTime ?? 0)*0.16)
        let atStation = abs((s.vehicle ?? World.center(World.stationTile)) - World.center(World.stationTile)) < 0.0001
        let stop = renewal?.oldNetwork != true && atStation && world.disaster == nil ?
            scheduled.flatMap { StationStop($0,at:travel,reduced:s.reduced) } : nil
        let newKey = BackdropKey(seed: world.seed, view: view, era: world.era, network: network.era, route: world.route,
                                 season: season, weather: weather, hour: Int(s.light.hour * 20),
                                 noon: s.uniformNoon, groundOnly:s.groundOnly, sites: world.tiles.map {
            SiteKey(site: $0.site, growth: $0.vegetation < 15 ? 0 : ($0.vegetation < 30 ? 1 : ($0.vegetation > 52 ? 3 : 2)),
                    altitude: $0.altitude, crater: $0.crater, hasStall: world.disaster == nil && world.economy.market?.tile == $0.id)
        })
        let w = view.width
        let route = Corridor(width: w)
        let seed = Int(truncatingIfNeeded: world.seed & 0xffff)
        let phase = s.reduced ? 0 : Int(s.time*6) % 96
        let step = s.reduced ? 0 : Int(s.time*12)
        func sunlight(_ x: Int) -> Sunlight {
            Sunlight(hour: s.uniformNoon ? 12 : s.light.local(at: Double(x) / Double(w)), weather: weather,
                     delay: Double(fleck(x + seed)%32) / 48 - 0.33)
        }
        if key != newKey || plate == nil {
            var r = Raster(width:w, height:s.groundOnly ? view.band : view.height)
            // The light sweeps across a mostly transparent strip. A new hour
            // does not require laying the track again or re-growing reeds.
            let sameFrame = key?.view == view && key?.groundOnly == newKey.groundOnly
            if !sameFrame || key?.seed != newKey.seed || key?.season != season ||
                key?.weather != weather || key?.sites != newKey.sites || !reuseScenery {
                var raw = Raster(width:w,height:40)
                raw.earth(world.tiles,seed,weather)
                raw.banks(world,season:season,weather:weather,seed:seed)
                if reuseScenery {
                    landInk = Raster.Overlay(raw,height:r.height,span:8)
                } else {
                    for i in stride(from:0,to:w,by:8) {
                        r.place(raw,w/2,0,sunlight(i),clip:i..<min(i+8,w))
                    }
                }
            }
            if let landInk {
                r.compose(landInk.lit(stride(from:0,to:w,by:8).map(sunlight)))
            }
            for tile in world.tiles where !tile.ground.water && tile.vegetation >= 15 {
                let id = tile.id, cx = route.center(id)
                let n = fleck(seed + id*73)
                let count = max(1, (w/24) / 27)
                for j in 0..<count {
                    let u = (id * w / 24) + (j * 2 + 1) * (w / 24) / (count * 2) + fleck(n+73*j)%17 - 8
                    if tile.site != nil && abs(u-cx) < 23 { continue }
                    let v = fleck(j*311 + n)
                    if (v % 4 == 1 && id > 9 && tile.site == nil) || (id < 4 && v%3 == 1) { continue }
                    if v % 6 == 1 || tile.vegetation < 30 {
                        r.place(.rock(v), u, 3, sunlight(u), snow: true)
                    } else if v % 3 == 1 || id < 5 || id == 19 {
                        r.place(.hedge(v), u, 4, sunlight(u), snow: true)
                    }
                }
                guard tile.vegetation > 52, !newKey.sites[tile.id].hasStall else { continue }
                if [0, 1, 4, 9, 16, 19].contains(id) || (tile.site == nil && [7,13,15,17,20].contains(id)) {
                    for j in 0..<max(1, w / (id == 4 ? 760 : 1920)) {
                        let u = cx + (n % 15 - 7) + (j%2 == 0 ? 1 : -1) * ((j+1)/2 * 15)
                        let v = n + j
                        let tree: Raster
                        if world.riverbank == .birch && (id == 4 || id == 0 || id == 19) {
                            tree = .birch(v,season:season)
                        } else {
                            tree = (id == 4 || v%2 == 0) ? .fir(v,snowy:weather == .snow) :
                                .willow(v%6,season:season,gust:0,memory:false)
                        }
                        r.place(tree, u, tile.altitude == 3 ? 6 : 5, sunlight(u), snow: true)
                    }
                }
            }
            if !sameFrame || key?.network != network.era || !reuseScenery {
                var railLayer = Raster(width:w,height:30)
                railLayer.track(network.era)
                if reuseScenery {
                    trackInk = Raster.Overlay(railLayer,height:r.height,span:16)
                } else {
                    var composite = Raster(width:w,height:r.height)
                    for i in stride(from:0,to:w,by:16) {
                        composite.place(railLayer,w/2,0,sunlight(i),clip:i..<min(w,i+16))
                    }
                    crossing = Raster.Overlay(composite)
                }
            }
            if let trackInk {
                crossing = trackInk.lit(stride(from:0,to:w,by:16).map(sunlight))
            }
            plate = r
            key = newKey
        }
        var r = plate!
        let tree = route.center(3)
        let breeze = (weather == .wind || weather == .storm || s.wind != 0) && !s.reduced
        let lean = breeze ? [0,1,2,1][phase%4] : (phase%10 > 7 ? 1 : 0)
        let hover = s.hover.map { Int($0*Double(w)) }
        let gust = hover.map { abs($0-tree) < 45 ? ($0 < tree ? 2 : -2) : lean } ?? lean
        if world.tiles[3].vegetation>52 {
            let tying = s.ceremony?.event == .ribbon && s.ceremony?.active == true
            r.place(.willow(4, season: season, gust: gust, memory: !tying && (world.ribbon || world.tiles[3].custom == .water)),
                    tree, 5, sunlight(tree), snow: true)
        } else {
            r.place(.youngTree(growth:world.tiles[3].vegetation,season:season,memory:world.ribbon),
                    tree,5,sunlight(tree),snow:true)
        }

        r.ripples(route, phase: step/2, light: s.light, uniform:s.uniformNoon)
        if s.wake != nil { r.disturb(world,s,weather) }
        let bank = world.riverbank
        if let market = world.economy.market, world.disaster == nil {
            let at = route.center(market.tile)
            if s.intersects(at,margin:30) {
                let p = renewal?.progress(market.tile) ?? 1
                let age = p < 0.5 ? renewal?.previous.era ?? world.era : world.era
                var stall = Raster.market(age,wheat:market.growsWheat,work:market.work,
                                          trading:market.trading(on:world.day),phase:phase)
                if p > 0 && p < 1 { stall.keepLowestRows(Int(abs(2*p-1)*33)) }
                r.place(stall,at,5,sunlight(at),snow:true)
                if p > 0 && p < 1 { r.scaffold(x:at,progress:p,phase:step,light:sunlight(at),span:w/24) }
            }
        }
        let lightWindows = !s.reduced && world.era >= .electric && s.chorus
        // Alternate mirrors along the same street, with in-fill on very wide screens.
        for tile in world.tiles {
            let p = renewal?.progress(tile.id) ?? 1
            let x = route.center(tile.id)
            if !s.intersects(x,margin:98) { continue }
            let v = fleck(seed + tile.id) % 4
            let district = p < 0.5 ? (renewal?.previous ?? world) : world
            let site = district.tiles[tile.id]
            let block = w/24
            if site.site == .home && district.era != .camp {
                if block < 44 && [11,13,15].contains(site.id) { continue }
                if block < (district.era == .orbital ? 54 : 61) && [13,15].contains(site.id) { continue }
            }
            if block < 39 && (site.id == 18 || (site.id == 20 && district.era >= .steam)) { continue }
            let building = Structure.resolve(site,era:district.era,route:district.route,land:bank)
            let construction = p > 0 && p < 1 && (tile.site != nil || renewal?.previous.tiles[tile.id].site != nil)
            let limit = Int(35 * min(1, abs(2*p-1)*1.2))
            guard let item = building else {
                if construction { r.scaffold(x:x,progress:p,phase:step,light:sunlight(x),span:w/24) }
                continue
            }
            let localPhase = [.turbine, .mill, .dish, .waterwheel].contains(item) && breeze ? step : phase
            let bell = district.era == .village &&
                (district.alternateBell ? item == .mill : (item == .granary || item == .woolDepot))
            let reuse = reuseScenery && !construction && !bell &&
                item != .archStation && item != .airlock && item != .gantry
            var lamps = sunlight(x)
            lamps.chorus = lightWindows
            if reuse {
                houses.draw(item,plot:tile.id,at:x,style:v,phase:localPhase,light:lamps,region:district.homeland,in:&r)
            } else {
                let onPad = world.launchReady || world.economy.studying != .payload ? 1.0 : world.economy.progress
                var module = item.sprite(variant:v,phase:localPhase,launched:s.launch || world.hasLaunched,
                                         assembly:item == .gantry ? onPad : 1,stop:stop,
                                         localHour:s.uniformNoon ? 12 : s.light.local(at:tile.position),homeland:district.homeland)
                if bell { module.villageBell(on:item,phase:phase,age:s.reduced ? nil : s.bell?.age) }
                if construction { module.keepLowestRows(limit) }
                r.place(module, x, 5, lamps, snow: item != .hearth)
            }
            if site.site == .home && w/24 > 86 && district.era != .camp {
                let offset = min(48,max(34,block/3))
                let u = x + (tile.id%2==0 ? -offset : offset)
                var windows = sunlight(u)
                windows.chorus = lightWindows
                if reuse {
                    houses.draw(item,plot:tile.id,at:u,style:(v+1)%4,phase:phase,light:windows,region:district.homeland,mirror:true,in:&r)
                } else {
                    var other = item.sprite(variant:(v+1)%4,phase:phase,homeland:district.homeland)
                    if construction { other.keepLowestRows(limit) }
                    r.place(other,u,5,windows,flip:true,snow:true)
                }
            }
            if item == .tent {
                let u = x - 35
                var hide = Structure.hide.sprite()
                if construction { hide.keepLowestRows(limit) }
                r.place(hide, u, 5, sunlight(u), snow: true)
            }
            if construction { r.scaffold(x:x,progress:p,phase:step,light:sunlight(x),span:w/24) }
        }
        if vacant {
            if let crossing { r.compose(crossing) }
            r.keepLowestRows(view.band)
            return r
        }
        if world.disaster == nil {
            var street = s
            street.renewal = renewal
            r.streetLife(network, street, weather, phase:phase)
            r.traffic(network,s,weather,phase:phase)
            if network.ferryOnly {
                r.brokenFootbridge(route,tone:sunlight(route.center(World.fordTile)),phase:phase)
            } else if let crossing {
                r.compose(crossing)
                r.waterfront(network,route,sunlight(route.center(World.fordTile)),phase:phase)
            }
        }
        // Ground rail is in front of the street. On elevated routes the
        // pedestrian promenade runs in the foreground, below the windows.
        if network.era < .electric && (world.disaster == nil || !world.flock.isEmpty) {
            r.inhabitants(world,s,weather,phase:phase,costume:network.era)
        }
        if world.disaster == nil, let rail = scheduled {
            let journey = rail.journey(at:travel)
            let departing = renewal?.oldNetwork == true
            let center = departing ? renewal?.outbound : (s.vehicle ?? journey.center)
            if let center, s.intersects(Int(center*Double(w)),margin:320) {
                r.train(rail, center:center, phase:step, hour:s.light, weather:weather,
                        moving:departing || !journey.stopped, uniform:s.uniformNoon,stop:stop,reduced:s.reduced)
            }
            r.portals(rail,at:center,light:s.light,weather:weather,uniform:s.uniformNoon)
        }
        // Mount the memorial on the near edge of the platform. The last
        // carriage used to cover the entire flag at the moment of recovery.
        if let ending = world.nightMemory?.ending, world.disaster == nil {
            r.northGateMemory(ending,station:route.center(World.stationTile),step:step)
        }
        if network.era >= .electric && (world.disaster == nil || !world.flock.isEmpty) {
            r.inhabitants(world,s,weather,phase:phase,costume:network.era)
        }
        r.fauna(world,s,weather,phase:phase)
        r.wildlife(world,s,weather,phase:phase)
        if let instance = s.meeting, instance.active {
            r.encounter(instance,world,s,weather)
        } else if let vignette = s.vignette, world.disaster == nil && renewal == nil {
            r.story(vignette,world,s,weather)
        }
        if let occasion = s.ceremony { r.ceremony(occasion,world:world,input:s,weather:weather) }
        r.heritage(world,s,phase:phase)
        if let witness = s.witness { r.witness(witness,world,s,weather) }
        r.weatherAndSpells(world,s,weather,phase:phase)
        if let event = s.calamity ?? CalamityFrame.current(world) {
            r.portent(event,input:s,phase:phase)
        }
        if !s.spells.isEmpty || s.bell != nil || s.stardust != nil { r.echoes(s,world:world) }
        if !s.groundOnly && view.sky >= 14 { r.sky(view, input:s, weather:weather) }
        if let clip = s.playback, s.closeUp && !s.groundOnly && !s.reduced {
            r.playMemory(clip,view:view)
        }
        return r
    }
}
