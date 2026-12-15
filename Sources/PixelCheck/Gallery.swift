import Foundation
import PixelArt
import WorldCore

extension Raster {
    func pixels(atScale width: Int, height: Int) -> Raster {
        var target = Raster(width:width,height:height)
        for y in 0..<height {
            for x in 0..<width {
                let c = read(x*self.width/width,y*self.height/height)
                if c != 0 { target.dot(x,y,c) }
            }
        }
        return target
    }
    func crop(_ x: Int, _ y: Int, _ w: Int, _ h: Int, gray: Bool = false) -> Raster {
        var result = Raster(width:w,height:h)
        for j in 0..<h {
            for i in 0..<w {
                let color = read(x+i,y+j)
                guard color != 0 else { continue }
                if gray {
                    let a = (color >> 16) & 255
                    let b = (color >> 8) & 255
                    let c = color & 255
                    let value = (a*54+b*183+c*19)/256
                    result.dot(i,j,value*0x010101)
                } else { result.dot(i,j,color) }
            }
        }
        return result
    }
}

func gallery(_ directory: String) {
    regionalGallery(directory)
    festivalGallery(directory)
    crisisGallery(directory)
    let seed: UInt64 = 1206
    let names = ["camp","village","kingdom","steam","electric","orbital"]
    let style: Ink = 0x16313b
    var contact = Raster(width:1728,height:6*122,background:style)
    var trains = Raster(width:1728,height:3*190,background:0xc5dee5)
    var gray = trains
    var detail = Raster(width:1520,height:3*184,background:style)
    var strip = Strip()
    for era in Era.allCases {
        let w = World.showcase(era,seed:seed)
        var input = SceneInput(time:2.4,light:Light(hour:12.12))
        input.showSun = false
        input.showMoon = false
        input.vehicle = 0.285
        input.uniformNoon = true
        input.launch = era == .orbital
        for band in [20,28,36] {
            let v = Viewport(width:1440,band:band)
            let art = strip.paint(w,in:v,input:input)
            let png = art.pixels(atScale:2880,height:2*(band+14))
            png.save("\(directory)/matrix/\(era.rawValue+1)-\(names[era.rawValue])-\(band)pt@2x.png")
        }
        let v = Viewport(width:864,band:20)
        input.vehicle = 0.525
        let full = strip.paint(w,in:v,input:input)
        let base = (5-era.rawValue)*122
        contact.rect(0,base,1728,122,era.rawValue%2 == 0 ? 0x17333d : 0x203d49)
        contact.stamp(full,x:0,y:base+28)
        if era >= .steam {
            let y = (5-era.rawValue)*190
            let inset = full.crop(712,0,432,40)
            let bw = full.crop(712,0,432,40,gray:true)
            trains.stamp(inset,x:0,y:y+12,scale:4)
            gray.stamp(bw,x:0,y:y+12,scale:4)
            var night = input
            night.light = Light(hour:2)
            night.uniformNoon = false
            night.closeUp = true
            let close = strip.paint(w,in:v,input:night)
            detail.stamp(close.crop(756,0,380,40),x:0,y:(5-era.rawValue)*184+12,scale:4)
        }
    }
    contact.save("\(directory)/SixEras.png")
    trains.save("\(directory)/ThreeTrains.png")
    gray.save("\(directory)/Silhouettes.png")
    detail.save("\(directory)/NightShift.png")
    var stops = Raster(width:1832,height:612,background:style)
    for era in [Era.steam,.electric,.orbital] {
        guard let rail = Rail(era:era) else { continue }
        let w = World.showcase(era,seed:seed,population:10)
        let port = Viewport(width:1440,band:20)
        let u = Int(Double(port.width)*World.center(World.stationTile))
        for (index,part) in [0.01,0.28,0.55,0.94].enumerated() {
            let t = rail.stationArrival + rail.dwell*part
            var frame = SceneInput(time:t,light:Light(hour:13))
            frame.closeUp = true
            frame.trainTime = t
            frame.showSun = false
            frame.showMoon = false
            let section = strip.paint(w,in:port,input:frame)
            stops.stamp(section.crop(u-55,0,110,40),x:4+index*458,y:(5-era.rawValue)*204+8,scale:4)
        }
    }
    stops.save("\(directory)/Platforms.png")
    var approaches = Raster(width:1920,height:612,background:style)
    for era in [Era.steam,.electric,.orbital] {
        guard let rail = Rail(era:era) else { continue }
        let w = World.showcase(era,seed:seed,population:8)
        for (i,edge) in [4,20].enumerated() {
            let port = Viewport(width:1280,band:20)
            var frame = SceneInput(time:0.86,light:Light(hour:12))
            frame.trainTime = rail.drivingTime * 0.21
            frame.showSun = false
            frame.showMoon = false
            frame.uniformNoon = true
            frame.vehicle = Double(edge)/24
            let picture = strip.paint(w,in:port,input:frame)
            let x = edge*port.width/24
            approaches.stamp(picture.crop(x-116,0,232,40),x:12+960*i,y:(5-era.rawValue)*204+12,scale:4)
        }
    }
    approaches.save("\(directory)/Portals.png")
    var contrast = Raster(width:2160,height:6*98,background:0xffffff)
    let view = Viewport(width:1080,band:20)
    var town = World.showcase(.electric,seed:seed,population:48)
    town.perform(Cast(.rain,tile:2))
    for i in 0..<6 {
        let row = (5-i)*98
        if i == 0 || i == 3 { contrast.rect(0,row,2160,98,0x000000) }
        if i == 2 || i == 5 {
            for x in 0..<2160 {
                let color: Ink = x%128 < 65 ? 0xb9ccd4 : 0x20313d
                contrast.rect(x,row,1,98,color)
            }
        }
        var input = SceneInput(time:2.4,light:Light(hour:i<3 ? 6 : 18))
        input.vehicle = 0.31
        let frame = strip.paint(town,in:view,input:input)
        contrast.stamp(frame,x:0,y:row+13)
    }
    contrast.save("\(directory)/DawnDusk.png")
    var rims = Raster(width:1920,height:3*2*102)
    for band in [20,28,36] {
        let i = (band-20)/8, y = 408-i*204
        for x in 0..<1920 {
            let base: Ink = x%286 < 143 ? 0x243047 : 0xcddfd5
            rims.rect(x,y,1,204,base)
        }
        var input = SceneInput(time:3.8,light:Light(hour:0))
        input.vehicle = 0.54
        input.groundOnly = true
        let v = Viewport(width:960,band:band)
        let scene = strip.paint(town,in:v,input:input)
        rims.stamp(scene.pixels(atScale:1920,height:band*2),x:0,y:y+114)
        rims.stamp(scene.emphasized(width:1920,height:band*2),x:0,y:y+12)
    }
    rims.save("\(directory)/Contrast.png")
    contactSheet(directory)
    natureSheet(directory)
    flightSheet(directory)
    marketSheet(directory)
    musicSheet(directory)
    meetingSheet(directory)
    storySheet(directory)
    routeSheet(directory)
    playbackSheet(directory)
    rebirthSheet(directory)
    print("Exported 18 working-scale PNGs, six-era overview, grayscale and lighting sheets to \(directory)")
}
