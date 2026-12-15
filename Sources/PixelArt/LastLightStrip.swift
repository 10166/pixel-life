import Foundation
import WorldCore

/// The same route and signposts condensed to a transparent, 40-pixel strip.
/// No horizon, vignette, fog plane or rain above the normal desktop band.
struct LastLightStrip {
    private var panel: Raster?
    private var key: Identity?
    private var lit: Raster?
    private var after: Raster?
    private var witness: (seed: UInt64, epoch: Int, tick: Int, image: Raster)?
    private struct Identity: Equatable {
        let width, height, lamps: Int
        let region: Homeland
        let dawn: SafeHaven?
        let origin: Nightfall?
        let seed: UInt64
    }

    mutating func remember(_ image: Raster, town: World) {
        if key != nil { self = LastLightStrip() }
        if town.nightWarning {
            witness = (town.seed,town.epoch,town.tick,image)
        } else if witness != nil { witness = nil }
    }

    mutating func paint(_ place: LastLight, world: World, view: Viewport, input: SceneInput) -> Raster {
        let w = view.width, h = input.groundOnly ? view.band : view.height
        let identity = Identity(width:w,height:h,lamps:place.rescued.count,region:place.region,
                                dawn:place.ending,origin:place.origin,seed:world.seed)
        if key != identity {
            let prior = world.beforeNight(place)
            var renderer = Strip()
            var setup = SceneInput(time:0,light:.init(hour:16))
            setup.reduced = true
            setup.groundOnly = input.groundOnly
            setup.weather = .clear
            let empty = renderer.paintTown(prior,in:view,input:setup,vacant:true)
            panel = empty.ruinedStrip(place)
            lit = nil
            after = nil
            if place.phase == .incoming {
                if let last = witness, last.seed == world.seed, last.epoch == world.epoch,
                   last.tick+1 == place.origin?.tick, last.image.width == w && last.image.height == h {
                    lit = last.image
                } else {
                    setup.light = input.light
                    setup.weather = prior.weather
                    setup.vehicle = World.center(World.stationTile)
                    lit = renderer.paintTown(prior,in:view,input:setup)
                }
                lit?.keepLowestRows(view.band)
            }
            key = identity
        }
        var r = panel!
        let frame = input.reduced ? 0 : Int(max(0,input.time)*12)%864_000
        let focus = Int(LastLight.bank(place.position(fraction:input.radioFraction))*Double(w))
        for site in Refuge.allCases {
            let x = place.dockX(site.position,width:w)
            let y = site == .relay ? 38 : (site == .garden ? 31 : 26)
            let ready = place.rescued.contains(site) || (site == place.target && place.phase == .escort)
            let bright = ready || input.reduced || (frame/3)%4 < 2
            r.rect(x-1,y-1,3,2,bright ? (ready ? 0xc6f898 : 0xffae4e) : 0x97392c)
            if bright { r.halo(x,y,7,ready ? 0xbaff85 : 0xff8635,143) }
        }
        let origin = place.dockX(LastLight.shelter,width:w)
        if place.ending == .passage {
            let age = input.reduced ? 190 : min(place.age,190)
            r.rescueBoat(origin-87+age/5,5,phase:frame/2)
        }
        if place.ending == nil {
            // Short rain strokes are restricted to opaque surfaces.
            for i in 0..<(w/11) {
                let f = fleck(i*747+41)
                let u = f%w, v = 38-((f/541+frame*(2+i%3))%37)
                for dv in 0...1 {
                    let c = r.read(u,v+dv)
                    if c != 0 { r.dot(u,v+dv,c.mixed(0xbad9cb,64)) }
                }
            }
        }
        let u = focus + max(0,11-abs(focus-origin)/2)
        r.miniatureRescue(place,at:u,frame:frame)
        r.keepLowestRows(view.band)
        if let progress = place.wave(input.radioFraction,reduced:input.reduced) {
            if place.restoring && after == nil {
                var renderer = Strip()
                var setup = SceneInput(time:input.time,light:input.light)
                setup.reduced = true
                setup.groundOnly = input.groundOnly
                var street = renderer.paintTown(world,in:view,input:setup)
                if let end = place.ending { street.northGateMemory(end,station:origin,step:0) }
                street.keepLowestRows(view.band)
                after = street
            }
            if let source = place.restoring ? after : lit {
                let fault = place.restoring ? World.stationTile : (place.origin?.fault ?? World.stationTile)
                return r.outage(source,progress:progress,origin:Corridor(width:w).center(fault),restoring:place.restoring)
            }
        }
        return r
    }
}

private extension Raster {
    mutating func miniatureRescue(_ place: LastLight, at x: Int, frame: Int) {
        let side = place.west ? -1 : 1
        let step = frame*2/3
        if place.phase == .escort, let site = place.target {
            for i in 0..<site.group {
                let u = x-side*(11+10*i)
                let role = site.travelers[i]
                let color: Ink = [0xffba42,0x72a8b7,0xf07d55,0xbcc769,0xd6935f,0x79afb8,0x9992bf][role]
                let traveler = Raster.pedestrian(place,role:role,color:color,phase:step+i)
                stamp(traveler,x:u-5,y:5,flip:place.west)
            }
        }
        let light = Raster.pedestrian(place,role:0,color:0xffba42,phase:place.walking ? step : 0)
        let buddy = x+side*(place.phase == .searching ? 14+abs(step%12-6) : 13)
        var dog = Raster(width:12,height:9)
        dog.box(2,2,8,4,0xc48542,Patina.night)
        dog.rect(7,4,4,4,Patina.night)
        dog.rect(8,5,2,2,0xe4a151)
        dog.rect(9,4,3,1,Patina.lamp)
        dog.line(3,3,0,6+step%3,Patina.white)
        dog.rect(7,3,2,1,0xe9562f)
        for i in [3,8] { dog.rect(i,place.walking && (step+i)%2 == 0 ? 1 : 0,1,2,Patina.white) }
        stamp(dog,x:buddy-6,y:4,flip:place.west)
        stamp(light,x:x-5,y:4,flip:place.west)
        halo(x+4*side,11,4,Patina.lamp,93)
    }

    static func pedestrian(_ place: LastLight, role: Int, color: Ink, phase: Int) -> Raster {
        let id = place.origin?.crew[role] ?? role
        let stage = place.origin?.stages[role] ?? .adult
        var p = Raster(width:11,height:16)
        let d = Patina.night, bob = phase%4 > 1 ? 1 : 0
        let s = 1+phase%3
        for i in [-1,1] {
            p.line(5+i,5,5+i*s,0,d)
            p.line(5+i,3,5+i*s,1,0x935534)
            p.rect(5+i*s,0,2,1,d)
        }
        p.box(2,3+bob,7,8,color,d)
        p.box(3,8+bob,7,7,color,d)
        p.rect(5,9+bob,5,4,d)
        p.rect(6,9+bob,3,3,Self.complexion(id))
        if stage == .elder { p.rect(5,9+bob,1,3,0xeee1cb) }
        p.dot(8,10+bob,d)
        p.rect(5,13+bob,3,1,color.mixed(Patina.white,111))
        p.rect(3,8+bob,4,1,Self.familyScarf(id))
        if role == 0 {
            p.box(0,4+bob,4,6,0x704329,d)
            p.rect(0,7+bob,3,1,0xe3974b)
            p.rect(6,5+bob,4,2,d)
            p.rect(9,6+bob,2,2,Patina.white)
        }
        if stage == .child {
            var child = Raster(width:11,height:13)
            for x in 1...9 {
                for y in 0..<child.height {
                    let c = p.read(5+(x-5)*5/4,y*5/4)
                    if c != 0 { child.dot(x,y,c) }
                }
            }
            return child
        }
        return p
    }

    func ruinedStrip(_ place: LastLight) -> Raster {
        let w = width
        var r = Raster(width:w,height:height)
        let safe = place.dockX(LastLight.shelter,width:w)
        let wreck = place.dockX(Refuge.tram.position,width:w)
        let garden = place.dockX(Refuge.garden.position,width:w)
        let mast = place.dockX(Refuge.relay.position,width:w)
        let stops = [safe,wreck,garden,mast]
        let d = Patina.night
        // Keep every roof, bridge pier and outcrop in its original column.
        // A small ramp maps the former saturated signs onto damp stone.
        let slate: [Ink] = [0x091a21,0x102b31,0x1a3436,0x25413e,0x3a5350,0x50665d,0x6a7f6e,0x819383]
        var lastWire: (Int,Int)?
        for x in 0..<w {
            let tile = x*24/w
            let water = place.origin?.ground[tile] == -1
            var top = 0
            for y in 0..<min(40,height) {
                let pixel = read(x,y)
                if pixel == 0 { continue }
                let value = (Int(pixel>>16 & 255)*2 + Int(pixel>>8 & 255)*5 + Int(pixel & 255))/8
                let warmth = place.ending == nil ? 0 : 45
                let color = slate[value/32].mixed(0xffc471,warmth)
                r.dot(x,y,water && y<6 ? color.mixed(0x42848a,92) : color)
                top = y
            }
            if top < 5 && !water { r.dot(x,4,0x646e55) }
            let f = fleck(x*991)
            if x%8 == 0 && !water {
                if f%3 == 1 { r.thicket(x,5,5,2+f%4,Patina.moss) }
                if f%4 == 0 && top > 14 {
                    r.ivy(x,min(36,top-1),4+f%5,4+f%12,(f>>4)%4==0 ? Patina.moss : Patina.grove)
                }
            }
            if x%35 == 7 && top > 20 && stops.allSatisfy({ abs(x-$0)>25 }) {
                let y = min(37,top+1)
                r.rect(x,y-4,1,6,d)
                if let (u,v) = lastWire, x-u < 96 {
                    r.looseWire(u,v,x,y,sag:4+f%6,ink:d)
                }
                lastWire = (x,y)
            }
        }
        // The submerged tram belongs to the ford. Signals and rescue
        // crews travel between the same districts as their journal pins.
        r.strandedTram(wreck,5,compact:true)
        r.box(safe-19,5,39,16,0x734930,d)
        r.rect(safe-5,5,11,12,d)
        r.rect(safe-3,5,7,10,0xf4ae53)
        for j in [-13,9] {
            r.box(safe+j,9,6,8,place.rescued.isEmpty ? Patina.glass : Patina.lamp,d)
        }
        let roof: Ink = place.region == .pacific ? 0xae4e30 : 0x345055
        for i in 0...4 { r.rect(safe-21+i*2,19+i,43-i*4,1,roof) }
        r.rect(safe-23,18,47,1,d)
        r.box(safe-6,21,13,13,0xc78c4c,d)
        r.box(safe-4,23,9,9,Patina.lamp,d)
        r.line(safe-1,25,safe+2,29,d)
        for i in 0...2 { r.rect(safe-8+i*2,33+i,17-i*4,1,roof) }
        switch place.region {
        case .jiangnan:
            for side in [-1,1] {
                r.rect(safe+side*18-1,13,3,5,0xff692b)
                r.line(safe+side*23,22,safe+side*19,19,d)
            }
        case .setouchi:
            r.rect(safe+14,20,1,18,d)
            r.rect(safe+15,33,7,3,0xdc5535)
            r.rect(safe+15,28,6,3,0x78b1bd)
        case .pacific:
            r.box(safe-19,23,9,8,0x935039,d)
            r.rect(safe-20,31,11,2,0x677163)
        }
        r.ivy(safe-21,20,8,8)
        r.ivy(safe+9,22,6,7)
        r.rect(safe-2,3,5,1,0xc77a3c)
        r.halo(safe,10,11,0xf09a43,94)
        r.box(garden-18,5,37,12,Patina.glass,d)
        for j in [-14,-7,1,10] { r.rect(garden+j,7,5,6,d) }
        for q in [-8,8] {
            for j in -8...8 {
                r.rect(garden+q+j,16,1,12-abs(j)/2,j%5==0 ? d : 0x597961)
                r.dot(garden+q+j,27-abs(j)/2,0xb7c078)
            }
            r.ivy(garden+q-5,19,10,7,Patina.moss)
        }
        r.rect(garden,24,1,8,d)
        r.box(mast-18,5,16,13,0x8d6038,d)
        r.ivy(mast-17,18,9,7)
        for side in [-1,1] {
            r.line(mast+side*9,5,mast,37,d)
            for i in 0...3 {
                r.line(mast+side*(8-i*2),6+i*7,mast-side*(6-i*2),13+i*7,0xad5c3d)
            }
        }
        for j in [13,20,27] { r.rect(mast-8,j,17,2,d) }
        r.rect(mast,28,1,11,d)
        if place.ending == .lights {
            for u in stride(from:16,to:w,by:42) {
                r.rect(u,8,2,3,Patina.lamp)
                r.halo(u,9,7,0xff9636,143)
            }
        }
        return r
    }
}
