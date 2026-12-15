import Foundation
import WorldCore

extension LastLight {
    /// The player's answer can skip the rest of the opening shot. Reduced
    /// motion goes directly to the stable picture at either end.
    func wave(_ fraction: Double, reduced: Bool) -> Double? {
        guard !reduced, phase == .incoming || restoring else { return nil }
        let tick = restoring ? restoreAge : age
        let span = restoring ? Self.restoreTicks : Self.ringTicks
        return min(1,(Double(tick)+min(1,max(0,fraction)))/Double(span-1))
    }

    func dockX(_ position: Int, width: Int) -> Int {
        Int(Self.bank(Double(position))*Double(width))
    }
}

extension Raster {
    /// Only the moving edge needs pixel blending. A district loses its
    /// power as a unit, with an irregular trailing edge of broken lamps.
    /// Never fill the desktop's transparent sky with the mixed colour.
    func outage(_ street: Raster, progress: Double, origin: Int, restoring: Bool) -> Raster {
        guard width == street.width, height == street.height else { return self }
        let source = restoring ? self : street, target = restoring ? street : self
        if progress <= 0 { return source }
        if progress >= 1 { return target }
        var image = Raster(width:width,height:height)
        let reach = max(origin,width-origin,1)
        let span = max(7,width/48)
        let front = Int(progress*372)-12
        for x in 0..<width {
            let block = x/span
            let distance = abs(origin-block*span-span/2)
            let lead = front - distance*220/reach - fleck(block+91)%18
            for y in 0..<height {
                let a = source.read(x,y), b = target.read(x,y)
                if (a | b) == 0 { continue }
                let offset = fleck((x/3)*11+(y/3)*173)%19
                let degree = (lead-offset)*3
                if degree <= 0 {
                    if a != 0 { image.dot(x,y,a) }
                } else if degree >= 256 {
                    if b != 0 { image.dot(x,y,b) }
                } else {
                    let t = fleck(x*573+y*3)%256
                    if a == 0 && t >= degree || b == 0 && t < degree { continue }
                    let color = a.mixed(b,degree)
                    let glow: Ink = restoring ? 0xffcc70 : 0x0b232c
                    let edge = max(0,103-abs(degree-89))
                    image.dot(x,y,color.mixed(glow,edge))
                }
            }
        }
        return image
    }

    /// Very small landmarks survive the night. Neither adds a HUD or
    /// changes the hit area of the real station underneath it.
    mutating func northGateMemory(_ end: SafeHaven, station x: Int, step: Int) {
        if end == .passage {
            let u = x-28
            rect(u-1,5,3,31,Patina.night)
            rect(u,6,1,30,0xcda06b)
            rect(u-1,36,3,2,Patina.lamp)
            dot(u,38,Patina.white)
            // A small white sail sewn into a vermilion swallowtail.
            for dx in 1...13 {
                let crest = (step/3+dx/2)%8
                let y = 26 + (crest <= 2 ? 1 : (crest >= 6 ? -1 : 0))
                rect(u+dx,y,1,9,0x752d27)
                rect(u+dx,y+1,1,7,0xe35530)
                rect(u+dx,y+7,1,1,0xffa548)
                if dx <= 7 {
                    rect(u+dx,y+2,1,1,Patina.white)
                    if dx >= 3 && dx <= 6 { rect(u+dx,y+4,1,dx-2,Patina.white) }
                }
                if dx > 10 { rect(u+dx,y+5-(dx-10),1,(dx-10)*2-1,Patina.night) }
            }
        } else {
            for side in [-1,1] {
                let post = x+side*28, bulb = post-side*5
                rect(post-1,5,3,26,Patina.night)
                rect(post,6,1,24,0x975737)
                line(post,31,bulb-side*3,31,Patina.night)
                line(post,28,bulb,31,Patina.night)
                box(bulb-3,20,7,9,0xc34f23,Patina.dark)
                rect(bulb-1,21,3,7,0xffaa36)
                rect(bulb,22,1,6,Patina.white)
                rect(bulb-4,28,9,2,Patina.rust)
                rect(bulb-2,30,5,1,0xffc669)
                rect(bulb,17,1,3,0xffb335)
                halo(bulb,25,10,0xff942f,94)
            }
        }
    }
}

extension Raster {
    /// An establishing shot of the existing station. Its platform is in
    /// exactly the same place as the shelter steps in the tracking shot.
    static func litStation(_ town: World, place: LastLight, light: Light) -> Raster {
        let width = LastLightCinema.width, height = LastLightCinema.height
        let view = Viewport(artWidth:1_248,sky:0)
        var strip = Strip()
        var setup = SceneInput(light:light)
        setup.closeUp = true
        setup.reduced = true
        setup.vehicle = World.center(World.stationTile)
        setup.groundOnly = true
        var scene = strip.paintTown(town,in:view,input:setup)
        let station = Corridor(width:view.width).center(World.stationTile)
        if let end = place.ending { scene.northGateMemory(end,station:station,step:0) }
        // Repeat the same bridge and sun from the detailed, flooded street.
        var dome = Raster(width:LastLight.length,height:height)
        dome.drownedSky(dawn:place.restoring,coast:place.region,district:town,signal:place.restoring ? nil : place)
        let left = LastLight.shelter-width/2
        var r = dome.slice(left..<(left+width))
        let dark = light.hour < 6 || light.hour > 18
        for y in 20..<height {
            for x in 0..<width {
                let c = r.read(x,y)
                r.dot(x,y,dark ? c.mixed(0x0a162f,181) : c.mixed(place.restoring ? 0xffc173 : 0x408ac1,50))
            }
        }
        for x in stride(from:5,to:width,by:26) {
            let f = fleck(x*239)
            if f%3 == 0 {
                r.waysideTree(x,22,29+f%24,dark ? Patina.grove : Patina.haze)
            }
        }
        r.rect(0,0,width,20,0x273e42)
        for x in 0..<width {
            for y in 0..<10 {
                let f = fleck(x/4+99*y)
                r.dot(x,y,r.read(x,19+2*(10-y)).mixed(f%11==0 ? 0x758376 : 0x14313c,127+f%83))
            }
        }
        r.stamp(scene,x:width/2-station*2,y:10,scale:2)
        for x in [2,19,51,380,419] { r.thicket(x,5,18,6+fleck(x)%6) }
        return r
    }
}

extension Raster {
    /// Keep the actual pre-crisis line of buildings on the far side of
    /// the water. Use the same projection as the search party on the Dock.
    mutating func rememberedSkyline(_ district: World, _ story: LastLight) {
        guard let origin = story.origin else { return }
        let scene = district.era == origin.prior ? district : World.filmTown(story)
        var renderer = Strip()
        var input = SceneInput(light:Light(hour:13))
        input.uniformNoon = true
        input.groundOnly = true
        input.weather = .clear
        input.reduced = true
        let city = renderer.paintTown(scene,in:Viewport(artWidth:width,sky:0),input:input,vacant:true)
        let haze: Ink = story.ending == nil ? 0x628887 : 0xc28256
        for x in 0..<width {
            let column = Int(LastLight.bank(Double(x))*Double(width))
            let block = min(23,column*24/width)
            if origin.ground[block] == -1 { continue }
            let gain = origin.blocks.contains(block) ? 144 : 84
            for y in 5..<40 {
                let c = city.read(column,y)
                if c == 0 { continue }
                let color = c.mixed(haze,173)
                dot(x,51+y,read(x,51+y).mixed(color,gain))
            }
        }
        if story.cause == .solar && story.ending == nil {
            for x in 0..<width {
                let u = Double(x)
                let tide = sin(u/29)+cos(u/53)
                let low = 115+Int(10*tide)
                let rise = 19+fleck(x/4)%17
                for dy in 0..<rise {
                    let y = low+dy, power = (rise-dy)*90/rise
                    dot(x,y,read(x,y).mixed(dy<4 ? 0xb3ffc5 : 0x63deba,power))
                }
            }
        }
    }

    mutating func damagedStation(_ story: LastLight) {
        let x = LastLight.shelter+63
        switch story.cause {
        case .runawayAI:
            // An empty platform indicator stuck on three red dashes.
            rect(x-1,18,3,37,Patina.night)
            box(x-13,47,27,13,0x48595a,Patina.dark)
            rect(x-11,49,23,8,Patina.night)
            for u in [-7,0,7] { rect(x+u-2,52,5,2,story.ending == nil ? 0xff6033 : 0xffdf92) }
            ivy(x+3,59,11,7)
        case .solar:
            // A fallen receiver, outlined against the flooded platform.
            rect(x-6,21,12,3,Patina.dark)
            line(x,22,x-7,41,0x32494d)
            for dx in -12...12 {
                let y = 36+dx*dx/17-dx/2
                rect(x-7+dx,y,1,3,0x294243)
                dot(x-7+dx,y+3,0x96aaa2)
            }
            line(x-7,38,x+1,51,0x4a5658)
            box(x-1,49,6,5,Patina.rust,Patina.night)
        case .blackout:
            // The feeder hangs limp beside the emergency generator.
            looseWire(x-27,84,x,36,sag:12,ink:Patina.night)
            box(x-9,22,22,14,0xb88344,Patina.dark)
            for i in 0..<5 { rect(x-5,25+i*2,8,1,Patina.dark) }
            rect(x+8,29,2,3,Patina.lamp)
            rect(x+7,35,2,8,Patina.dark)
        default: break
        }
    }
}
