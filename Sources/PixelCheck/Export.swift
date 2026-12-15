import Foundation
import PixelArt
import WorldCore
import ImageIO
import UniformTypeIdentifiers

extension Raster {
    func save(_ path: String) {
        let url = URL(fileURLWithPath:path)
        do {
            try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
            guard let dest = CGImageDestinationCreateWithURL(url as CFURL,UTType.png.identifier as CFString,1,nil)
            else { throw CocoaError(.fileWriteUnknown) }
            CGImageDestinationAddImage(dest,image(),nil)
            guard CGImageDestinationFinalize(dest) else { throw CocoaError(.fileWriteUnknown) }
        } catch {
            FileHandle.standardError.write(Data("Export failed \(path) — \(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }
}

func contactSheet(_ directory: String) {
    let groups = Era.allCases.map { era in Structure.allCases.filter { $0.era == era } }
    let columns = groups.map(\.count).max() ?? 1
    var board = Raster(width:columns*76,height:6*52,background:0x15333e)
    for (i,row) in groups.enumerated() {
        let y = (5-i)*52
        if i%2 == 0 { board.rect(0,y,board.width,52,0x1d404b) }
        for (j,structure) in row.enumerated() {
            let sprite = structure.sprite(variant:2,phase:4,launched:true).illuminated()
            board.stamp(sprite,x:2+j*76,y:y+8)
        }
    }
    var enlarged = Raster(width:board.width*3,height:board.height*3)
    enlarged.stamp(board,x:0,y:0,scale:3)
    enlarged.save(directory + "/Districts.png")

    var items = Raster(width:6*245,height:3*212,background:0x182b39)
    for (i,piece) in Keepsake.allCases.enumerated() {
        let x = i%6*245, y = (2-i/6)*212
        items.rect(x+4,y+4,237,204,i%2 == 0 ? 0x1d404b : 0x203a49)
        items.stamp(.keepsake(piece),x:x+12,y:y+16,scale:5)
    }
    items.save(directory + "/Keepsakes.png")
    var dogs = Raster(width:1400,height:3*113,background:0x203b46)
    for row in 0..<3 {
        let y = (2-row)*113
        dogs.rect(0,y,1400,14,0x253036)
        dogs.rect(0,y+11,1400,3,0xa9cd6a)
        for phase in 0..<10 {
            let frame = Raster.dog(coat:row,phase:phase,running:phase<8,
                                   sitting:phase==8,attentive:phase==9)
            dogs.stamp(frame,x:8+phase*140,y:y+14,scale:5)
        }
    }
    dogs.save(directory + "/Sheepdogs.png")

    var celebrations = Raster(width:3*508,height:2*252,background:0x15313d)
    let site = 10
    var painter = Strip()
    let viewport = Viewport(artWidth:2880,sky:12)
    for (i,spell) in Spell.allCases.enumerated() {
        var world = World(seed:1206)
        for _ in 0..<3 { world.perform(Cast(spell,tile:site)) }
        for _ in 0..<110 { world.step(override:.clear) }
        let local = spell.custom.night ? 21.0 : 13.5
        var input = SceneInput(time:3.5,light:Light(hour:local-12+24*World.center(site)))
        input.showSun = false
        input.showMoon = false
        input.closeUp = true
        input.ceremony = CeremonyFrame(.custom,age:3.5,tile:site)
        let scene = painter.paint(world,in:viewport,input:input)
        let x = (i%3)*508, y = (1-i/3)*252
        let crop = scene.crop(Int(World.center(site)*Double(viewport.width))-48,0,100,44)
        celebrations.rect(x,y,506,250,spell.custom.night ? 0x112432 : 0x225261)
        celebrations.stamp(crop,x:x+3,y:y+14,scale:5)
    }
    celebrations.save(directory + "/Fairs.png")
}

func storySheet(_ directory: String) {
    var board = Raster(width:1668,height:4*203,background:0x0f252e)
    let era: [Era] = [.camp,.village,.steam,.kingdom,.kingdom,.camp,.electric,.village,.village,.electric,.orbital,.village]
    let base = World(seed:1206)
    let view = Viewport(artWidth:2880,sky:20)
    var renderer = Strip()
    for tale in Legend.book {
        let id = tale.id
        let changed = [7,8,9,11].contains(id)
        let world = base.illustrating(id,era:era[id],changed:changed)
        let tile = tale.location(in:world,changed:changed)
        let x = World.center(tile)
        let local = tale.localHour == 0 ? 2 : tale.localHour
        let hour = Light(hour:local - 12 + 24*x)
        let age = [0.97,4.8,4.75,1.5,3.3,0.8,0.8,0.6,1.2,2.0,3.7,2.85][id]
        var input = SceneInput(time:age,light:hour)
        input.closeUp = true
        input.showSun = false
        input.showMoon = false
        input.vignette = Vignette(id,world:world,time:age,changed:changed,preview:true)
        input.vehicle = 0.68
        if id == 0 {
            input.bell = BellPulse(at:x+0.012,age:0.75,orbital:false)
        }
        let art = renderer.paint(world,in:view,input:input)
        let corner = Int(Double(art.width)*x) - 69
        let offsetX = id%3*556, offsetY = (3-id/3)*203
        board.rect(offsetX+3,offsetY+3,550,197,id%2==0 ? 0x203f48 : 0x19333e)
        board.stamp(art.crop(corner,0,137,40),x:offsetX+4,y:offsetY+16,scale:4)
    }
    board.save(directory + "/BaysideStories.png")
}

func routeSheet(_ directory: String) {
    var card = Raster(width:1560,height:4*176,background:0x17343b)
    var strip = Strip()
    for row in 0..<4 {
        let era: Era = row < 2 ? .village : .kingdom
        let route: Route = row%2 == 0 ? .fields : .pasture
        let w = World.showcase(era,route:route)
        var input = SceneInput(time:4.4)
        input.uniformNoon = true
        let frame = strip.paint(w,in:Viewport(artWidth:1650,sky:0),input:input)
        let y = (3-row)*176
        card.rect(0,y,1560,176,row%2 == 0 ? 0xd3e6df : 0xc1d7e5)
        card.stamp(frame.crop(524,0,520,40),x:0,y:y+22,scale:3)
    }
    card.save(directory + "/TwoRoutes.png")
}

func playbackSheet(_ directory: String) {
    let live = World(seed:1206)
    let launched = live.illustrating(0,era:.orbital)
    var strip = Strip()
    let surface = Viewport(artWidth:2200,sky:22)
    var sheet = Raster(width:6*314-2,height:248,background:0x142c36)
    for (i,t) in [0.25,1.23,1.74,2.53,3.37,4.9].enumerated() {
        var input = SceneInput(time:t,light:Light(hour:20))
        input.playback = .launch(t)
        input.showMoon = false
        input.showSun = false
        input.closeUp = true
        input.launch = true
        let art = strip.paint(launched,in:surface,input:input)
        let x = Int(World.center(World.launchTile)*Double(surface.width))
        sheet.stamp(art.crop(x-58,0,78,62),x:i*314,y:0,scale:4)
        if i>0 { sheet.rect(i*314-2,0,2,248,0x385560) }
    }
    sheet.save(directory+"/InOrbit.png")
}

func rebirthSheet(_ directory: String) {
    var world = World.showcase(.orbital,seed:89)
    for _ in 0..<30_000 where !world.hasLaunched { world.step() }
    let surface = Viewport(artWidth:1410,sky:0)
    var paint = Strip()
    var sheet = Raster(width:1664,height:6*176,background:0x0d222c)
    var last = 0
    let times = [-1,3,28,128,360,605]
    let backdrops: [Ink] = [0x223444,0x513846,0x584047,0x344150,0x1b4445,0x153544]
    for (i,t) in times.enumerated() {
        if i == 1 { world.perform(Cast(.meteor,tile:13,held:1.58)) }
        if t >= 0 {
            for _ in last..<t { world.step(override:.clear) }
            last = t
        }
        var input = SceneInput(time: max(0,Double(t)/5+1.7),light:Light(hour:3))
        input.weather = .clear
        input.closeUp = true
        input.showMoon = false
        input.showSun = false
        let row = paint.paint(world,in:surface,input:input)
        let y = (5-i)*176
        sheet.rect(0,y,1664,173,backdrops[i])
        sheet.stamp(row.crop(554,0,416,40),x:0,y:y+8,scale:4)
    }
    sheet.save(directory+"/Rebirth.png")
}

func natureSheet(_ directory: String) {
    var card = Raster(width:1692,height:3*202,background:0xb6d6de)
    var strip = Strip()
    var homes = Raster(width:1728,height:3*190,background:0x172f39)
    var done = Set<Riverbank>()
    let v = Viewport(artWidth:1680,sky:0)
    for seed: UInt64 in 0..<48 {
        let world = World(seed:seed)
        let bank = world.riverbank
        guard done.insert(bank).inserted else { continue }
        let line = Riverbank.allCases.firstIndex(of:bank)!
        var s = SceneInput(time:3.5)
        s.uniformNoon = true
        s.weather = .clear
        s.wake = PointerWake(x:0.094,direction:1,age:0.3)
        let art = strip.paint(world,in:v,input:s)
        let y = (2-line)*202
        card.rect(0,y,1692,200,[0xc9e1e5,0xdce5df,0xf0dfc0][line])
        card.stamp(art.crop(10,0,423,40),x:0,y:y+12,scale:4)
        for era in [Era.steam,.electric,.orbital] {
            let city = World.showcase(era,seed:seed,population:8)
            var scene = s
            scene.vehicle = 0.8
            let picture = strip.paint(city,in:v,input:scene)
            let start = Int(Double(v.width)*World.center(10))-44
            homes.stamp(picture.crop(start,0,140,40),x:(era.rawValue-3)*576+8,y:(2-line)*190+9,scale:4)
        }
    }
    card.save(directory+"/Riverbanks.png")
    homes.save(directory+"/LocalHomes.png")
}

func flightSheet(_ directory: String) {
    var plate = Raster(width:1536,height:528,background:0x142e36)
    for (i,species) in RiverBird.allCases.enumerated() {
        for pose in 0...7 {
            var tile = Raster(width:24,height:22,background:[0x9cd9d9,0x327089,0xe2b37e][i])
            tile.bird(BirdFlight(kind:species,x:12,y:10,stroke:pose,east:true),close:true)
            plate.stamp(tile,x:192*pose,y:176*(2-i),scale:8)
        }
    }
    plate.save(directory + "/Wings.png")
}


func marketSheet(_ directory: String) {
    var result = Raster(width:1800,height:450,background:0x16303d)
    for (row,wheat) in [true,false].enumerated() {
        for era in Era.allCases {
            let stall = Raster.market(era,wheat:wheat,trading:true,phase:2).illuminated()
            let x = era.rawValue*300, y = (1-row)*225
            result.rect(x,y,298,222,row == 0 ? 0x21434e : 0x182b39)
            result.rect(x,y+9,298,6,row == 0 ? 0x86b952 : 0x50884b)
            result.rect(x,y,298,9,0x5e3b3a)
            result.stamp(stall,x:x+13,y:y+15,scale:7)
        }
    }
    result.save(directory+"/Markets.png")
}


func musicSheet(_ directory: String) {
    var result = Raster(width:1560,height:640,background:0x142c37)
    var strip = Strip()
    for era in Era.allCases {
        let world = World.showcase(era,population:36)
        var performance = StreetMusic()
        var frame: Concert?
        for n in 0...40 {
            frame = performance.advance(world,seconds:1.0/15,energy:n%8 == 0 ? 0.96 : 0,allowed:true)
        }
        guard let song = frame else { continue }
        let viewport = Viewport(artWidth:2400,sky:0)
        var input = SceneInput(time:2.8,light:Light(hour:9.2+24*World.center(song.tile)))
        input.music = song
        input.weather = .clear
        input.closeUp = true
        input.vehicle = 0.76
        input.beat = 1
        let image = strip.paint(world,in:viewport,input:input)
        let center = Int(Double(viewport.width)*World.center(song.tile))
        let card = image.crop(center-64,0,128,40)
        let x = era.rawValue%2*780, y = (2-era.rawValue/2)*213
        result.rect(x+6,y+6,768,200,0x1e3a48)
        result.stamp(card,x:x+70,y:y+6,scale:5)
    }
    result.save(directory + "/StreetMusic.png")
}

func meetingSheet(_ directory: String) {
    var page = Raster(width:1578,height:532,background:0xf5edd8)
    var artist = Strip()
    let view = Viewport(artWidth:2400,sky:0)
    for (i,pair) in Meeting.allCases.enumerated() {
        let x = 6+(i%2)*786, y = 6+(1-i/2)*263
        let seed = World.showcase(pair.era,population:24)
        let pos = World.center(pair.tile)
        var input = SceneInput(time:5.68,light:Light(hour:pair.hour-12+pos*24))
        input.meeting = MeetingFrame(pair,age:5.68)
        input.closeUp = true
        input.groundOnly = true
        input.weather = pair.weather
        input.vehicle = 0.58
        let row = artist.paint(seed,in:view,input:input)
        page.rect(x,y,780,257,[0x18273b,0x173549,0xc8dcd7,0x13253d][i])
        let picture = row.crop(Int(pos*Double(view.width))-78,0,156,40)
        page.stamp(picture,x:x,y:y+12,scale:5)
    }
    page.save(directory + "/Meetings.png")
}
