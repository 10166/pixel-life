import Foundation
import PixelArt
import WorldCore

/// Each cell uses the same seed, phase and camera. No UI or wallpaper is sampled.
func regionalGallery(_ directory: String) {
    let columns = Homeland.allCases.count
    let w = 156, h = 47
    var contact = Raster(width:w*columns,height:h*6,background:0x183644)
    for (i,region) in Homeland.allCases.enumerated() {
        for era in Era.allCases {
            let y = (5-era.rawValue)*h
            contact.rect(i*w,y,w-1,h-1,(era.rawValue+i)%2 == 0 ? 0x204552 : 0x254c59)
            contact.rect(i*w,y+3,w-1,2,0x548a78)
            contact.rect(i*w,y+5,w-1,1,0x9ac364)
            let left: Structure = [.tent,.hut,.court,.terraceHouse,.apartments,.habitat][era.rawValue]
            let main: Structure = [.hearth,.granary,.gate,.archStation,.northStation,.airlock][era.rawValue]
            let first = left.sprite(variant:0,phase:10,homeland:region).illuminated()
            let second = main.sprite(phase:10,localHour:10.25,homeland:region).illuminated()
            let third = left.sprite(variant:3,phase:4,homeland:region).illuminated()
            contact.stamp(first,x:i*w-10,y:y+6)
            contact.stamp(third,x:i*w+94,y:y+6)
            contact.stamp(second,x:i*w+42,y:y+6)
        }
    }
    contact.pixels(atScale:contact.width*4,height:contact.height*4).save(directory+"/Homelands.png")
    // The same working resident and the same waterline, independently of era.
    let cell = 100, row = 32
    var journeys = Raster(width:cell*columns,height:row*6,background:0x193b4c)
    for (j,region) in Homeland.allCases.enumerated() {
        for era in Era.allCases {
            let x = j*cell, y = (5-era.rawValue)*row
            journeys.rect(x,y,cell-1,row-1,(j+era.rawValue)%2 == 0 ? 0x2c5166 : 0x3f6473)
            journeys.rect(x,y+3,cell-1,2,0x288898)
            journeys.rect(x,y+1,cell-1,2,0x245c73)
            journeys.rect(x,y+1,51,4,0x65534a)
            journeys.rect(x,y+5,51,2,0xaa8155)
            for a in [5,21,36] { journeys.rect(x+a,y+6,6,1,0xe8ad65) }
            for (n,pose) in [Pose.walking,.working].enumerated() {
                let icon = Raster.person(era:era,pose:pose,phase:2+2*n,job:.work,variant:4,close:true,homeland:region)
                journeys.stamp(icon.illuminated(),x:x+3+n*23,y:y+7)
            }
            if era >= .village {
                let boat = Raster.boat(era,phase:3,homeland:region)
                journeys.stamp(boat.illuminated(),x:x+62,y:y+4)
                journeys.rect(x+58,y+3,5,1,0xa6e7d2)
                journeys.rect(x+82,y+3,8,1,0xa6e7d2)
            } else {
                journeys.stamp(Raster.sheep(phase:1,bell:true).illuminated(),x:x+59,y:y+7)
                journeys.rect(x+51,y+1,38,6,0x5a7e51)
                journeys.rect(x+51,y+6,38,1,0xc3de6d)
            }
        }
    }
    journeys.pixels(atScale:journeys.width*5,height:journeys.height*5).save(directory+"/LocalTravel.png")
    var strip = Strip()
    let view = Viewport(artWidth:1344,sky:12)
    var space = Raster(width:624,height:6*52,background:0x1f3a50)
    var banks = Raster(width:360,height:47*6,background:0x264756)
    let busy = Viewport(artWidth:2644,sky:12)
    var arrival = Raster(width:270,height:3*46,background:0x244657)
    // Reproduce the full station from a real tour. Showcase towns do
    // not have the same work shifts, destinations or household sizes.
    var busyTown = World(seed:1206)
    for _ in 0..<(329*World.ticksPerDay) { busyTown.step() }
    precondition(busyTown.era == .orbital && busyTown.people.count == 48)
    for (i,region) in Homeland.allCases.enumerated() {
        var live = busyTown
        live.chooseHomeland(region)
        var input = SceneInput(time:497,light:Light(hour:11))
        input.uniformNoon = true
        input.showSun = false
        input.showMoon = false
        input.closeUp = true
        input.trainTime = Rail.maglev.stationArrival+1.3
        let station = strip.paint(live,in:busy,input:input)
        arrival.stamp(station.crop(busy.width*29/48-135,0,270,40),x:0,y:(2-i)*46+3)
        for era in Era.allCases {
            let world = World.showcase(era,seed:1206,population:12,homeland:region)
            var s = SceneInput(time:2.4,light:Light(hour:12))
            s.uniformNoon = true
            s.showSun = false
            s.showMoon = false
            s.vehicle = 0.53
            let still = strip.paint(world,in:view,input:s)
            let bank = still.crop(view.width*13/48-60,0,120,40)
            banks.stamp(bank,x:i*120,y:3+(5-era.rawValue)*47)
            if era == .orbital {
                let y = (2-i)*104
                space.rect(0,y+52,624,52,0x5d8ba3)
                space.stamp(still.crop(618,0,624,40),x:0,y:y+56)
                s.uniformNoon = false
                s.light = Light(hour:4.2)
                s.time = 6.5
                s.launch = true
                s.trainTime = Rail.maglev.stationArrival+1.3
                s.vehicle = nil
                let dark = strip.paint(world,in:view,input:s)
                space.stamp(dark.crop(618,0,624,40),x:0,y:y+5)
            }
        }
    }
    arrival.pixels(atScale:arrival.width*5,height:arrival.height*5).save(directory+"/RushHour.png")
    space.pixels(atScale:space.width*3,height:space.height*3).save(directory+"/Spaceport.png")
    banks.pixels(atScale:banks.width*4,height:banks.height*4).save(directory+"/Waterfronts.png")
}

func festivalGallery(_ directory: String) {
    let width = 160, height = 46, view = Viewport(artWidth:1740,sky:12)
    var panel = Raster(width:3*width,height:height*3,background:0x183544)
    var painter = Strip()
    for (j,region) in Homeland.allCases.enumerated() {
        var w = World.showcase(.village,seed:1206,population:9,homeland:region)
        guard let item = w.gatherAtHome() else { continue }
        let u = view.width*region.gatheringPlace/24
        var reel = Retelling(item,in:w,width:view.width)
        for (i,t) in [1.66,3.46,5.27].enumerated() {
            let (scene,input) = reel.frame(at:t,in:w,width:view.width,sun:false,moon:false)
            let image = painter.paint(scene,in:view,input:input)
            let base = (2-j)*height
            panel.rect(i*width,base,width-1,height-1,j == 0 ? 0x18283c : 0x42657e)
            panel.stamp(image.crop(u-38,0,width-1,40),x:i*width,y:base+2)
        }
    }
    panel.pixels(atScale:panel.width*4,height:panel.height*4).save(directory+"/Homecoming.png")
}

func crisisGallery(_ directory: String) {
    let view = Viewport(artWidth:1584,sky:12)
    let width = 117, height = 48
    var panel = Raster(width:width*4,height:height*4,background:0x183543)
    var painter = Strip()
    for (i,cause) in Calamity.allCases.enumerated() {
        let era: Era = [.village,.kingdom,.camp,.steam,.kingdom,.electric,.orbital,.orbital][i]
        let tile = [World.fordTile,14,3,8,12,18,17,20][i]
        let scene = World.showcase(era,seed:1206,population:11,homeland:Homeland.allCases[i%3])
        let u = Int(World.center(tile)*Double(view.width))
        for j in 0...1 {
            var input = SceneInput(time:1.83,light:Light(hour:24*World.center(tile)))
            input.calamity = CalamityFrame(cause,tile:tile,state:j == 0 ? .warning : .strike,age:3.4)
            input.showSun = false
            input.showMoon = false
            input.vehicle = 0
            let art = painter.paint(scene,in:view,input:input)
            let x = (i%2*2+j)*width, y = (3-i/2)*height
            panel.rect(x,y,width-1,height-1,j == 0 ? 0x244657 : 0x1c3446)
            panel.stamp(art.crop(u-width/2,0,width-1,40),x:x,y:y+3)
        }
    }
    panel.pixels(atScale:panel.width*4,height:panel.height*4).save(directory+"/Crises.png")
}
