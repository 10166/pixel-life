import Foundation
import PixelArt
import WorldCore

func verifyArt() throws {
    var encountered: Set<Structure> = []
    var strip = Strip()
    var hashes = Set<[UInt32]>()
    for era in Era.allCases {
        for route in [Route.fields, .pasture] {
            let w = World.showcase(era,route:route)
            for tile in w.tiles where tile.site != nil {
                guard let item = Structure.resolve(tile,era:era,route:route) else {
                    throw CheckFailure(text:"Missing art in \(era) tile \(tile.id)")
                }
                try check(item.era == era,"forbidden old building: \(item.rawValue)")
                if tile.id == 10 && era >= .steam {
                    var outlines = Set<[Bool]>()
                    for bank in Riverbank.allCases {
                        guard let local = Structure.resolve(tile,era:era,route:route,land:bank) else {
                            throw CheckFailure(text:"missing local home")
                        }
                        try check(local.era == era && outlines.insert(local.sprite().pixels.map { $0 != 0 }).inserted,
                                  "a local home has the same silhouette")
                        encountered.insert(local)
                    }
                }
                encountered.insert(item)
                let pixels = item.sprite(phase:12).pixels
                try check(pixels.contains(where: { $0 != 0 }),"empty asset \(item.rawValue)")
            }
        }
        let person = Raster.person(era:era,pose:.working,phase:2,job:.work,variant:1)
        try check(hashes.insert(person.pixels).inserted,"distinct era costumes")
        let walking = Raster.person(era:era,pose:.walking,phase:0,job:.work,variant:1)
        try check(walking.pixels != person.pixels,"work animation")
    }
    try check(Set(Structure.allCases).subtracting(encountered) == [.hide],"complete asset list")
    for band in [20,28,36] {
        let view = Viewport(width:1440,band:band)
        let heights = [6.0,12,18,23.9999,0]
        for era in [Era.steam,.electric,.orbital,.camp,.orbital,.village,.kingdom] {
            let world = World.showcase(era)
            for (i, hour) in heights.enumerated() {
                var s = SceneInput(time:4.22,light:Light(hour:hour))
                s.weather = [Weather.snow,.rain,.storm,.clear,.wind][i]
                s.showSun = false
                s.showMoon = false
                s.load = 1
                s.beat = 1
                s.launch = era == .orbital
                let image = strip.paint(world,in:view,input:s)
                try check(!image.pixels.prefix(view.width*view.sky).contains(where: { $0 != 0 }),
                          "opaque sky in \(era) \(band) at \(hour)")
                try check(image.pixels.suffix(view.width).allSatisfy { $0 != 0 }, "broken baseline")
                s.showMoon = true
                s.showSun = true
                let sky = strip.paint(world,in:view,input:s)
                try check(sky.pixels.suffix(view.width*40) == image.pixels.suffix(view.width*40),"objects must be independent of sun visibility")
                let celestial = sky.pixels.prefix(view.width*view.sky).filter { $0>0 }.count
                let actual = [true,false].map { Orb(sun:$0,view:view,light:s.light,weather:s.weather!).image().pixels.filter { $0>0 }.count }.reduce(0,+)
                try check(celestial == actual,"wrapped sun and crescent stay complete")
                var cold = Strip()
                let direct = cold.paint(world,in:view,input:s)
                try check(sky.pixels == direct.pixels,"cache from prior era must never leak")
            }
        }
    }
    try check(Rail(era:.kingdom) == nil && Rail(era:.steam) == .steam && Rail(era:.electric) == .bullet &&
              Rail(era:.orbital) == .maglev,"train selection")
    var silhouettes = Set<[Bool]>()
    for railway in Rail.allCases {
        let art = railway.train(width:2880,phase:1)
        try check(silhouettes.insert(art.pixels.map { $0>0 }).inserted,"train silhouettes")
        try check(railway.deck + railway.clearance + art.height < 40,"vehicle above band")
        var last = 0.0
        var stop = false
        for i in 0..<1000 {
            let pos = railway.journey(at:railway.period * Double(i)/1000)
            try check(pos.center + 1e-9 >= last,"vehicle jumped backward")
            if pos.stopped {
                try check(pos.speed == 0 && pos.center == World.center(World.stationTile),"station stop")
                stop = true
            }
            last = pos.center
        }
        try check(stop,"train must call at North Gate")
        for i in -3...103 {
            let t = railway.stationArrival + railway.dwell * Double(i)/100
            let opened = StationStop(railway,at:t)
            let train = railway.journey(at:t)
            try check((opened != nil) == train.stopped,"no doors at speed")
            if let opened {
                try check((0...1).contains(opened.opening) && (0...1).contains(opened.transfer) &&
                          !opened.activity.isEmpty,"normalized unloading state")
                if opened.transfer > 0 && opened.transfer < 1 { try check(opened.opening == 1,"closed on cargo") }
                if i < 3 || i > 97 { try check(opened.opening == 0,"doors still open at departure") }
            }
        }
        let era: Era = railway == .steam ? .steam : railway == .bullet ? .electric : .orbital
        let town = World.showcase(era)
        for band in [20,28,36] {
            for width in [400.0,1024.0,1440.0,2560.0] {
                let v = Viewport(width:width,band:band)
                var stages = Set<[Ink]>()
                for part in [0.0, 0.28, 0.55, 0.73] {
                    var s = SceneInput(time:0,light:Light(hour:3.5))
                    s.showSun = false
                    s.showMoon = false
                    s.trainTime = railway.stationArrival + railway.dwell*part
                    let frame = strip.paint(town,in:v,input:s)
                    try check(frame.pixels.prefix(v.width*v.sky).allSatisfy { $0 == 0 },"platform went above strip")
                    stages.insert(frame.crop(v.width*29/48-41,0,82,40).pixels)
                }
                try check(stages.count >= 3,"static stop for \(railway) at \(width) and \(band) pt")
            }
        }
    }
    let vehicle = Rail.bullet.train(width:2880,phase:0)
    for row in 0..<vehicle.height {
        for col in 0..<vehicle.width/2 {
            try check((vehicle.read(col,row) != 0) == (vehicle.read(vehicle.width-col-1,row) != 0),"asymmetric bullet cab")
        }
    }
    let source = World.showcase(.electric)
    let view = Viewport(width:1440,band:20)
    var input = SceneInput(time:3)
    input.vehicle = 0.3
    let regular = strip.paint(source,in:view,input:input)
    input.closeUp = true
    let magnified = strip.paint(source,in:view,input:input)
    for y in 24..<40 {
        for x in 0..<view.width {
            try check(regular.read(x,y) == magnified.read(x,y),"desktop and detail skyline")
        }
    }
    for era in Era.allCases.dropFirst() {
        let former = World.showcase(Era(rawValue:era.rawValue-1)!)
        let new = World.showcase(era)
        var change = Renewal(from:former,departure:14.8)
        var stage = SceneInput(time:2.3)
        stage.showSun = false
        stage.showMoon = false
        stage.trainTime = 0
        var fresh = Strip()
        let clean = fresh.paint(new,in:view,input:stage)
        var previous = 0.0
        for n in 0...55 {
            change.elapsed = Double(n)/10
            stage.renewal = change
            if let x = change.outbound {
                try check(x >= previous && change.oldNetwork, "retired train has one departure")
                previous = x
            }
            let frame = strip.paint(new,in:view,input:stage)
            try check(!frame.pixels.prefix(view.width*view.sky).contains(where: { $0 != 0 }),"construction above band")
            if n == 24 { try check(frame.pixels != clean.pixels,"missing renovation") }
            if change.elapsed >= Renewal.duration {
                try check(frame.pixels == clean.pixels,"construction or old rolling stock survived replacement")
            }
        }
    }
    print("PASS  progressive rebuild, outgoing train, clearance and complete cutover")
    print("PASS  6 eras × 3 heights, clothes, tracks, station stops, light/snow, sky alpha, shared camera, era cleanup")
}

func verifyAshes() throws {
    var painter = Strip()
    let view = Viewport(width:1320,band:20)
    var input = SceneInput(time:1.7,light:Light(hour:1))
    input.showMoon = false
    input.showSun = false
    var silhouettes: Set<[Ink]> = []
    for era in Era.allCases {
        var town = World.showcase(era)
        town.perform(Cast(.meteor,tile:14,held:2))
        for tick in 0...600 {
            if [0,1,5,15,27,44,80,115,145,260,315,455,578,600].contains(tick) {
                input.reduced = false
                let picture = painter.paint(town,in:view,input:input)
                try check(picture.pixels.prefix(view.width*view.sky).allSatisfy { $0 == 0 },
                          "flying debris escaped desktop limits")
                if tick == 145, let ruin = town.disaster?.ruins.first(where:{ $0.site == .landmark }) {
                    let x = Int(Double(view.width) * World.center(ruin.tile))
                    let piece = picture.crop(x-12,5,24,16)
                    silhouettes.insert(piece.pixels)
                }
                if tick == 0 {
                    input.reduced = true
                    let still = painter.paint(town,in:view,input:input)
                    try check(still.pixels != picture.pixels,"reduce motion skips moving shock and old skyline")
                }
                if tick == 600 { try check(town.disaster == nil && town.era == .camp,"ruins cleared") }
            }
            town.step(override:.clear)
        }
    }
    try check(silhouettes.count == Era.allCases.count,"era-specific broken roofs")
    print("PASS  6 eras of ruins, travelling shock, reduced motion, regrowth and transparent sky")
}

func verifyStreetLayout() throws {
    var world = World.showcase(.electric,population:48)
    var smallest = 48
    for _ in 0..<96 {
        for _ in 0..<9 { world.step() }
        for width in [445,850,1650,2880,5120] {
            let layout = StreetLayout(world,width:width)
            try check(layout.people.count == 48 && Set(layout.visible).count == layout.visible.count,"duplicate commuters")
            let centers = layout.visible.map { layout.people[$0] }.sorted()
            for (a,b) in zip(centers,centers.dropFirst()) {
                try check(b-a >= 10,"one pedestrian covers the next")
            }
            for i in layout.visible {
                let x = Double(layout.people[i])/Double(width)
                try check(layout.nearest(to:x) == i,"tap must identify the visible resident")
                try check(abs(x-world.people[i].x) < 0.024,"presentation spacing moved someone away from their task")
            }
            if width == 2880 { smallest = min(smallest,layout.visible.count) }
        }
    }
    let clump = world.projected(people:Array(repeating:0.521,count:48),sheep:Array(repeating:0.19,count:4))
    for i in clump.people.indices {
        let street = StreetLayout(clump,width:1200,selected:i)
        try check(street.visible.contains(i),"selected resident culled")
    }
    try check(smallest >= 33,"excessive culling at target desktop scale")
    print("PASS  480 crowd layouts, direct resident selection, focus retention, at least \(smallest)/48 visible at 1440 pt")
}

func checkRiverBanks() throws {
    var habitats = Set<Riverbank>()
    var seen = Set<[Ink]>()
    let v = Viewport(artWidth:1680,sky:28)
    var strip = Strip()
    for seed: UInt64 in 0..<48 {
        let world = World(seed:seed)
        guard habitats.insert(world.riverbank).inserted else { continue }
        let original = world
        var s = SceneInput(time:4.7,light:Light(hour:5.6))
        s.showSun = false
        s.showMoon = false
        s.weather = .clear
        let first = strip.paint(world,in:v,input:s)
        try check(seen.insert(first.crop(0,0,420,40).pixels).inserted,"distinct scenery")
        for x in [0.0,World.center(1),World.center(6),0.96,1] {
            s.wake = PointerWake(x:x,direction:x<0.5 ? -1 : 1,age:0.19)
            s.hover = x
            let art = strip.paint(world,in:v,input:s)
            try check(art.pixels != first.pixels && art.pixels.prefix(v.width*v.sky).allSatisfy { $0 == 0 },
                      "pointer wake missing or outside ground")
            s.hover = nil
            s.wake = PointerWake(x:x,direction:1,age:0.71)
            try check(strip.paint(world,in:v,input:s).pixels == first.pixels,"wake should disappear")
        }
        s.reduced = true
        let still = strip.paint(world,in:v,input:s)
        s.wake = PointerWake(x:0.72,direction:-1,age:0.07)
        try check(strip.paint(world,in:v,input:s).pixels == still.pixels,"no pointer wake with reduced motion")
        var w = world
        w.perform(Cast(.meteor,tile:3))
        let center = Int(World.center(3)*Double(v.width))
        let broken = strip.paint(w,in:v,input:s).crop(center-14,24,28,16)
        w.perform(Cast(.grow,tile:3))
        let growing = strip.paint(w,in:v,input:s).crop(center-14,24,28,16)
        try check(broken.pixels != growing.pixels && w.riverbank == original.riverbank && original == world,
                  "a scorched tree can return without changing native shrubs")
        w.perform(Cast(.meteor,tile:19,held:1.5))
        for _ in 0..<602 { w.step() }
        try check(w.riverbank == original.riverbank && w.epoch == 2,"riverbank inherited")
    }
    try check(habitats.count == 3,"all habitats present")
    print("PASS  three native riverbanks, pointer wake, grass and water, regrowth and cross-epoch geography")
}
func testContour() throws {
    var painter = Strip()
    var pixels = 0
    for era in Era.allCases {
        for height in [20,28,36] {
            let view = Viewport(width:1440,band:height)
            var input = SceneInput(time:2.15,light:Light(hour:0))
            input.groundOnly = true
            let frame = painter.paint(.showcase(era),in:view,input:input)
            try check(frame.height == 40,"the desktop alpha band has exactly 40 logical pixels")
            for scale in [1,2] {
                let h = height*scale, w = 1440*scale
                let outlined = frame.emphasized(width:w,height:h)
                var changed = 0
                for y in 0..<h {
                    for x in 0..<w {
                        let c = outlined.pixels[y*w+x]
                        let original = frame.pixels[(2*y+1)*frame.height/(2*h)*frame.width+(2*x+1)*frame.width/(2*w)]
                        try check(c>>24 == original>>24,"outline changed alpha")
                        if c != original {
                            let i = y*w+x
                            try check(c != 0 && y>0 && x>0 && x<w-1 && y<h-1 &&
                                      (outlined.pixels[i-1] == 0 || outlined.pixels[i+1] == 0 ||
                                       outlined.pixels[i-w] == 0 || outlined.pixels[i+w] == 0),
                                      "outline is thicker than one pixel")
                            changed += 1
                        }
                    }
                }
                try check(changed > 10,"missing outline")
                pixels += w*h
            }
        }
    }
    print("PASS  one-pixel contours on 1× / 2× across 18 scenes; unchanged alpha at \(pixels) samples")
}
func testOpticalCut() throws {
    var full = Strip(), cut = Strip()
    var count = 0
    let places = [0.0,0.0845,0.234,World.center(3),0.31,0.482,0.594,0.69,0.873,0.945,1.0]
    for era in Era.allCases {
        let w = World.showcase(era,population:48)
        for width in [445,1600,2880,5120] {
            for zoom in [2.0,3.0,4.0] {
                let extent = Viewport(artWidth:width,sky:Int(164/zoom)-40)
                var input = SceneInput(time:3.42+zoom,light:Light(hour:zoom*4))
                input.closeUp = true
                input.weather = zoom == 2 ? .snow : zoom == 3 ? .storm : .wind
                input.bell = BellPulse(at:0.45,age:0.75,orbital:false)
                input.resident = 16
                input.trainTime = (Rail(era:era)?.stationArrival ?? 0) + 1.7
                input.vignette = Vignette(3,world:w,time:2.25)
                input.ceremony = CeremonyFrame(.ribbon,age:2.3)
                input.spells = [SpellEcho(Cast(.rain,tile:4),at:input.time-0.5,conducted:false,contained:true)]
                let whole = full.paint(w,in:extent,input:input)
                for target in places {
                    let camera = LensProjection(width:width,points:854,center:target,zoom:zoom)
                    let fragment = cut.paintLens(w,in:extent,input:input,camera:camera)
                    try check(camera.layerX <= 0 && camera.layerX > -zoom*2 && camera.offset >= 0 &&
                              camera.layerX+Double(fragment.width)*zoom >= 854 &&
                              camera.offset+camera.visible <= 1.00000001,"camera covers the entire lens")
                    try check(whole.slice(camera.columns).pixels == fragment.pixels,
                              "lens clipping changed pixels at \(era.title), \(width), \(zoom), \(target)")
                    count += 1
                }
            }
        }
    }
    print("PASS  \(count) exact lens comparisons, all scales, both edges, station, weather and ceremony")
}

func testBirdFlights() throws {
    let world = World.showcase(.electric,seed:1206)
    let width = 2880
    var species = Set<RiverBird>()
    var left = false, right = false
    var gliding = 0, scudding = 0
    var input = SceneInput()
    for frame in 0..<3*59*15 {
        input.time = Double(frame)/15
        input.light = Light(hour:Double(frame)/160)
        input.weather = Weather.allCases[(frame/90)%Weather.allCases.count]
        if let lead = BirdFlight.position(0,world:world,scene:input,width:width) {
            input.wake = PointerWake(x:Double(lead.x)/Double(width),direction:frame%2 == 0 ? 1 : -1,
                                     age:Double(frame%10)/15)
        }
        for i in 0..<3 {
            guard let f = BirdFlight.position(i,world:world,scene:input,width:width) else { continue }
            if f.east { right = true } else { left = true }
            if f.gliding { gliding += 1 } else { scudding += 1 }
            species.insert(f.kind)
            try check((10...33).contains(f.y),"birds must remain in the ground layer")
        }
        input.wake = nil
    }
    try check(species.count == 3 && left && right && gliding > 0 && scudding > 0,"three complete flights")
    var portraits = Set<[Ink]>()
    for bird in RiverBird.allCases {
        var wings = Set<[Ink]>()
        for i in 0...7 {
            var stamp = Raster(width:32,height:53)
            let f = BirdFlight(kind:bird,x:16,y:33,stroke:i,east:true)
            stamp.bird(f,close:true)
            try check(stamp.pixels.prefix(32*13).allSatisfy { $0 == 0 },"wings above roof height")
            wings.insert(stamp.pixels)
            portraits.insert(stamp.pixels)
        }
        try check(wings.count >= 7,"wings must bend on the upstroke")
    }
    try check(portraits.count >= 21,"three distinct sets of flight poses")
    input = SceneInput(time:21,light:Light(hour:12))
    input.weather = .clear
    let regular = BirdFlight.position(0,world:world,scene:input,width:width)!
    input.light = Light(hour:0)
    let night = BirdFlight.position(0,world:world,scene:input,width:width)!
    try check(night.y > regular.y,"birds avoid the bright station at night")
    input.light = Light(hour:12)
    input.weather = .storm
    let storm = BirdFlight.position(0,world:world,scene:input,width:width)!
    try check(storm.y < regular.y,"flight falls before rain")
    input.wake = PointerWake(x:Double(storm.x)/Double(width),direction:1,age:0.35)
    let startled = BirdFlight.position(0,world:world,scene:input,width:width)!
    try check(startled.y > storm.y && startled.x > storm.x,"mouse startles a flock")
    input.reduced = true
    let resting = BirdFlight.position(0,world:world,scene:input,width:width)
    input.time = 80
    input.wake = nil
    try check(BirdFlight.position(0,world:world,scene:input,width:width) == resting,"reduced motion stills the flock")
    var land = world
    land.perform(Cast(.meteor,tile:2,held:1.5))
    for _ in 0..<299 { land.step() }
    try check(BirdFlight.position(0,world:land,scene:input,width:width) == nil,"wait until regeneration")
    land.step()
    try check(BirdFlight.position(0,world:land,scene:input,width:width) != nil && land.flock.isEmpty,
              "first birds fly over ruins before sheep return")
    print("PASS  3 migratory species, 24 wing poses, weather, light, pointer and a silent return")
}


func testTownComparison() throws {
    let earlier = World.showcase(.kingdom,seed:1)
    let later = World.showcase(.electric,seed:1)
    var original = Strip(), current = Strip(), frames = 0
    var scene = SceneInput(time:4,light:Light(hour:14.25))
    scene.closeUp = true
    scene.vehicle = World.center(14)
    for points in [445,1440,2560] {
        let view = Viewport(artWidth:points,sky:19)
        for place in [0,3,7,14,21,23] {
            for scale in [2.0,3.0,4.0] {
                let lens = LensProjection(width:points,points:531.5,center:World.center(place),zoom:scale)
                let a = original.paintLens(earlier,in:view,input:scene,camera:lens)
                let b = current.paintLens(later,in:view,input:scene,camera:lens)
                for fraction in [-0.02,0,0.04,0.39,0.5,0.96,1,1.02] {
                    let edge = Int(((531.5*fraction-lens.layerX)/scale).rounded())
                    var comparison = a
                    comparison.reveal(b,after:edge)
                    for y in 0..<a.height {
                        for x in 0..<a.width where comparison.read(x,y) != (x<edge ? a : b).read(x,y) {
                            throw CheckFailure(text:"the present roof has to replace transparent earlier pixels too")
                        }
                    }
                    frames += 1
                }
            }
        }
    }
    print("PASS  \(frames) same-scale comparison frames, both coasts, roof gaps and out-of-panel cuts")
}


func testSurfaceStride() throws {
    var frames = 0
    for (sw,sh,w,h) in [(3,3,3,3),(121,39,93,20),(191,40,347,72),(3000,40,1440,20),
                         (3591,40,5029,56),(2844,40,5120,72),(5120,40,5120,40),(4011,40,5120,56)] {
        var actor = Raster(width:sw,height:sh)
        let pitch = w+23
        let guardPixel: Ink = 0x12428472
        var storage = [Ink](repeating:guardPixel,count:pitch*h)
        let mapping = EdgeMap(actor,width:w,height:h)
        for n in 0...38 {
            if n == 0 || n == 14 || n == 26 {
                actor = Raster(width:sw,height:sh)
                actor.rect(0,0,sw,3,0x75b983)
                for q in stride(from:0,to:sw,by:19) { actor.rect(q,2,7,6+q%19,0xe6cfab) }
            } else if n == 28 {
                actor = Raster(width:sw,height:sh,background:0x71a6a8)
            } else if n % 7 != 0 {
                let x = n*487%sw
                let y = n*853%sh
                actor.rect(x,y,4,3,0x266c89)
                actor.dot(0,sh-1-n%sh,0xfe904e)
                actor.dot(sw-1,n%sh,0xf5d689)
                actor.line(sw/2-3,sh/2,sw/2+n%23,sh/2+n%15,0xa61d47)
            }
            storage.withUnsafeMutableBufferPointer { mapping.draw(actor,into:$0,stride:pitch) }
            let reference = actor.emphasized(width:w,height:h)
            for row in 0..<h {
                let offset = row*pitch
                try check(storage[offset..<(offset+w)].elementsEqual(reference.pixels[(row*w)..<(row*w+w)]),
                          "padded surface mismatch at \(sw)→\(w), line \(row), frame \(n)")
                try check(storage[(offset+w)..<(offset+pitch)].allSatisfy { $0 == guardPixel },"row padding overwritten")
            }
            frames += 1
        }
    }
    print("PASS  \(frames) padded high-contrast frames match full redraw with guard pixels intact")
}


func testStreetMusic() throws {
    var shapes = Set<[Bool]>()
    var samples = 0
    for era in Era.allCases {
        let world = World.showcase(era,population:48)
        let original = world
        var ensemble = StreetMusic()
        var strip = Strip()
        var music: Concert?
        for n in 0...112 {
            let energy = n <= 48 && n%8 == 0 ? 1.0 : 0.0
            music = ensemble.advance(world,seconds:1.0/15,energy:energy,allowed:true)
            if n < 8 || n >= 108 { try check(music == nil,"isolated sound or performers remained too long") }
            if n >= 8 && n <= 96 { try check(music != nil,"early dispersal") }
            guard let music else { continue }
            if n == 48 {
                let beat = Raster.instrument(era,music:music)
                let rest = Raster.instrument(era,music:Concert(player:music.player,tile:music.tile,count:music.count,
                                                               progress:1,sinceHit:0.43))
                try check(beat.pixels != rest.pixels,"no response to music in \(era)")
                shapes.insert(beat.pixels.map { $0 != 0 })
                let reduced = StreetLayout(world,width:1440,reduced:true,music:music)
                let blocked = StreetLayout(world,width:1440,ceremony:CeremonyFrame(.grid,age:2),music:music)
                try check(reduced.concert == nil && blocked.concert == nil,"reduced motion and ceremonies take priority")
            }
            if ![8,14,23,32,48,78,92,101].contains(n) { continue }
            for width in [320,470,719,1440,2880,5120] {
                let view = StreetLayout(world,width:width,music:music)
                let x = Double(view.people[music.player])/Double(width)
                try check(view.actor == music.player && view.nearest(to:x) == music.player,"missed musician")
                try check(view.visible.filter { $0 == music.player }.count == 1,"performer appears twice")
                if music.progress == 1 {
                    try check(view.animals.allSatisfy { key in
                        abs(Double(view.position(of:key) ?? 0)-x*Double(width)) >= 18
                    },"animal covers player")
                }
                var input = SceneInput(time:Double(n)/15,light:Light(hour:19.3))
                input.music = music
                input.closeUp = true
                input.street = view
                let viewport = Viewport(artWidth:width,sky:14)
                let camera = LensProjection(width:width,points:680,center:x,zoom:4)
                let full = strip.paint(world,in:viewport,input:input)
                let detail = strip.paintLens(world,in:viewport,input:input,camera:camera)
                try check(full.slice(camera.columns).pixels == detail.pixels,"concert changes across camera boundary")
                samples += 1
            }
        }
        try check(world == original,"music must never change simulation history")
    }
    try check(shapes.count == 6,"an instrument silhouette was reused")
    print("PASS  6 original instruments, \(samples) animated concert frames, audience, hit tests and dispersal")
}

func testValleySong() throws {
    var samples = 0
    var sounds = Set<Data>()
    for era in Era.allCases {
        let world = World.showcase(era,population:48)
        for reply in [false,true] {
            let sample = Score.knock(era,reply:reply)
            try check(sample.count > 8500 && String(data:sample.prefix(4),encoding:.ascii) == "RIFF","invalid knock")
            sounds.insert(sample)
        }
        for beat in 0..<12 {
            let t = ValleySong.start+Double(beat)*ValleySong.step+0.016
            var live = SceneInput(time:t,light:Light(hour:12))
            live.valleySong(world,at:t,replies:5)
            let silence = beat == 7
            try check((live.beat == 0) == silence && (live.chorus == (beat == 3 || beat == 11)),"missing rest \(era)")
            guard let played = live.music else { throw CheckFailure(text:"silent drummer") }
            try check(played.dancers.count == 2 && !played.dancers.contains(played.player),"solo or duplicated player")
            for width in [470,1440,5120] {
                var paint = Strip()
                let display = Viewport(artWidth:width,sky:18)
                let eye = LensProjection(width:width,points:680,center:World.center(ValleySong.tile),zoom:3)
                live.closeUp = true
                let full = paint.paint(world,in:display,input:live)
                let clip = paint.paintLens(world,in:display,input:live,camera:eye)
                try check(full.slice(eye.columns).pixels == clip.pixels,"lens cut rhythm \(era) \(width)")
                if live.chorus && width == 1440 {
                    var other = live
                    other.chorus = false
                    let dim = paint.paint(world,in:display,input:other)
                    try check((full.pixels != dim.pixels) == (era >= .electric),"lights \(era)")
                }
                samples += 1
            }
        }
    }
    try check(sounds.count == 12,"sound timbres")
    print("PASS  \(samples) live beats and rests, 12 original notes, modern window responses")
}

func testFacades() throws {
    var cache = Strip(), direct = Strip(reuseScenery:false)
    var checks = 0
    for seed: UInt64 in [1,17,1206] {
        for era in Era.allCases {
            let w = World.showcase(era,seed:seed,route:seed == 1 ? .fields : .pasture,population:48)
            let old = World.showcase(Era(rawValue:era.rawValue-1) ?? .camp,seed:seed)
            for width in [320,851,2145,5120] {
                let viewport = Viewport(artWidth:width,sky:28)
                for i in 0..<28 {
                    let n = i/4
                    let t = Double(n*7)+Double(i%4)/30
                    let hour = [5.6,6.15,14.04,22.92,16.1,18.2,11.1][n]
                    var s = SceneInput(time:t,light:Light(hour:hour))
                    s.weather = [.snow,.snow,.rain,.wind,.clear,.snow,.storm][n]
                    s.groundOnly = i%2 == 0
                    s.closeUp = i%2 == 1
                    s.reduced = i == 12 || i == 13
                    s.chorus = i%5 < 2
                    s.bell = BellPulse(at:World.center(3),age:Double(i)/22,orbital:false)
                    if n == 6 && era != .camp {
                        s.renewal = Renewal(from:old,departure:3.5,elapsed:Double(i%4)*1.36)
                    }
                    let expected = direct.paint(w,in:viewport,input:s)
                    let image = cache.paint(w,in:viewport,input:s)
                    try check(expected.pixels == image.pixels,"cached facade \(era) width=\(width) t=\(t) seed=\(seed)")
                    let again = cache.paint(w,in:viewport,input:s)
                    try check(expected.pixels == again.pixels,"warm facade \(era) width=\(width) t=\(t) seed=\(seed)")
                    checks += 2
                }
            }
        }
    }
    let hours = [0.0,5.7,6.0,6.3,7.2,11.9,12.0,17.8,18.0,18.2,23.9,0.0]
    for era in Era.allCases {
        var town = World.showcase(era,seed:9284,population:48)
        for width in [371,1440,2145,5120] {
            let view = Viewport(artWidth:width,sky:28)
            for (i,hour) in hours.enumerated() {
                var s = SceneInput(time:Double(i)/4,light:Light(hour:hour))
                s.groundOnly = i < 6
                s.weather = width > 1500 ? .snow : .clear
                if i == 9 { town.perform(Cast(.bolt,tile:14)) }
                let ref = direct.paint(town,in:view,input:s)
                let image = cache.paint(town,in:view,input:s)
                try check(ref.pixels == image.pixels,"relit scenery \(era) width=\(width) local hour=\(hour)")
                checks += 1
            }
        }
    }
    print("PASS  \(checks) exact facade comparisons, including seasons, mirror, local lamps, construction and snowfall")
}
