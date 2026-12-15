import AppKit
import Foundation
import ImageIO
import PixelArt
import WorldCore

extension InstallerArt {
    /// Each camera follows a genuine, seekable record in a separate bay.
    /// This backdrop goes under the transparent game layer on the web only.
    private static func scenery(_ region: Homeland, width: Int, height: Int) -> Raster {
        var background = Raster(width:width,height:height)
        let high, low, hills, glow: Ink
        switch region {
        case .jiangnan: (high,low,hills,glow) = (0x101e38,0x46607c,0x213850,0xffdc8a)
        case .setouchi: (high,low,hills,glow) = (0x1e5266,0xa4dfd6,0x53858b,0xcdecd5)
        case .pacific: (high,low,hills,glow) = (0x5f475f,0xffb56b,0x9a5960,0xffeb9e)
        }
        let orb = width-(region.evening ? 51 : 26)
        let altitude = region.evening ? 40 : 31
        for j in 0..<height {
            let line = blend(low,high,by:min(1,Double(j)/Double(height-6)))
            background.rect(0,j,width,1,line)
            if j<altitude+20 {
                for x in orb-23...orb+23 {
                    let r = hypot(Double(x-orb),Double(j-altitude))
                    if r>=20 || region == .setouchi { continue }
                    let c = region == .jiangnan ? 0.18 : 0.46
                    background.dot(x,j,blend(line,glow,by:c*pow(1-r/20,2)))
                    if r<8 {
                        if region == .jiangnan && hypot(Double(x-orb-4),Double(j-altitude-2))<8 { continue }
                        background.dot(x,j,glow)
                    }
                }
            }
        }
        var dice = Dice(seed:831)
        for _ in 0..<34 {
            let x = 2+dice.pick(width-14), y = 24+dice.pick(height-26)
            if region.evening {
                background.dot(x,y,dice.pick(4)==0 ? 0xffeebb : 0x819cb2)
            } else if y<42 {
                let w = dice.pick(9)+4
                let ink = blend(background.read(x,y),glow,by:0.28)
                background.rect(x,y,w,1,ink)
                if w>8 { background.rect(x+2,y+1,w/2,1,ink) }
            }
        }
        for distance in 0...1 {
            var h = 12
            for x in 0..<width {
                let wave = sin(Double(x)/13+Double(distance)*4)
                h = max(-2,min(2,h+dice.pick(3)-1))
                let f = cos(Double(x)/5+0.4)
                let peak = 14 + Int(wave*5+f*2) + h - distance*6
                if peak<0 { continue }
                background.rect(x,0,1,peak,blend(hills,low,by:distance == 0 ? 0.31 : 0))
            }
        }
        return background
    }

    static func festivities(at output: URL) throws {
        let view = Viewport(artWidth:1800,sky:12)
        let cell = 192, height = 66, count = 96, scale = 3
        let regions = Homeland.allCases, total = cell*regions.count
        let width = total*scale, h = height*scale
        let backgrounds = regions.map { scenery($0,width:cell,height:height) }
        var stories: [Retelling] = []
        for region in regions {
            var w = World.showcase(.village,seed:1206,population:9,homeland:region)
            guard let event = w.gatherAtHome() else { throw CocoaError(.fileReadCorruptFile) }
            stories.append(Retelling(event,in:w,width:view.width))
        }
        var painters = regions.map { _ in Strip() }
        var reel = InstallAnimation(width:width,height:h,frames:count)
        let url = output.appendingPathComponent("Coasts.png")
        for n in 0..<count {
            let t = Double((n+41)%count)/12
            let image = try autoreleasepool { () throws -> CGImage in
                var sheet = Raster(width:total,height:height,background:0x19374a)
                for (i,region) in regions.enumerated() {
                    let archive = stories[i].base
                    let (world,scene) = stories[i].frame(at:t,in:archive,width:view.width,sun:false,moon:false)
                    let sceneArt = painters[i].paint(world,in:view,input:scene)
                    var panel = backgrounds[i]
                    let origin = view.width*region.gatheringPlace/24
                    let shift = region == .jiangnan ? 58 : (region == .setouchi ? 57 : 42)
                    panel.stamp(sceneArt,x:shift-origin,y:2)
                    panel.rect(0,0,cell,2,0x193744)
                    sheet.stamp(panel,x:cell*i,y:0)
                    if i>0 { sheet.rect(i*cell-1,0,2,height,0x142937) }
                }
                guard let g = CGContext(data:nil,width:width,height:h,bitsPerComponent:8,bytesPerRow:0,
                                       space:CGColorSpace(name:CGColorSpace.sRGB)!,
                                       bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)
                else { throw CocoaError(.fileWriteUnknown) }
                g.interpolationQuality = .none
                g.draw(sheet.image(),in:CGRect(x:0,y:0,width:width,height:h))
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(cgContext:g,flipped:false)
                defer { NSGraphicsContext.restoreGraphicsState() }
                for (i,place) in regions.enumerated() {
                    let x = i*cell*scale+28
                    let a: [NSAttributedString.Key:Any] = [
                        .font:NSFont.systemFont(ofSize:28,weight:.semibold),
                        .foregroundColor:NSColor(srgbRed:1,green:0.975,blue:0.85,alpha:1)
                    ]
                    let caption = NSAttributedString(string:place.locality+"  ·  "+place.gathering,attributes:a)
                    caption.draw(at:NSPoint(x:x,y:h-54))
                }
                guard let result = g.makeImage() else { throw CocoaError(.fileWriteUnknown) }
                return result
            }
            try reel.add(image,delay:n%3==0 ? 0.084 : 0.083)
            if n == 0 || n == 14 || n == 67 {
                try savePNG(image,at:output.appendingPathComponent("Coasts-\(n).png"),scale:1)
            }
        }
        try reel.finish(url)
        guard let reader = CGImageSourceCreateWithURL(url as CFURL,nil),
              CGImageSourceGetCount(reader)==count else { throw CocoaError(.fileWriteUnknown) }
        for i in 0..<count {
            guard let f = CGImageSourceCreateImageAtIndex(reader,i,nil),f.width==width,f.height==h
            else { throw CocoaError(.fileReadCorruptFile) }
        }
        print("PASS three shore celebrations · \(count) frames · 8 s × 2")
    }
}

extension InstallerArt {
    private static func pixels(_ image: CGImage) throws -> Data {
        let width = image.width, height = image.height
        var value = Data(count:width*height*4)
        try value.withUnsafeMutableBytes { (bytes: UnsafeMutableRawBufferPointer) in
            guard let c = CGContext(data:bytes.baseAddress,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,
                                    space:CGColorSpace(name:CGColorSpace.sRGB)!,
                                    bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)
                else { throw CocoaError(.fileReadCorruptFile) }
            c.draw(image,in:CGRect(x:0,y:0,width:width,height:height))
        }
        return value
    }

    /// A fixed camera lets the party cross the frame while the rain, deer
    /// and foliage keep their own rhythms. Encode only the changed pixels.
    static func longWalk(at output: URL) throws {
        let width = LastLightCinema.width*2, height = LastLightCinema.height*2
        let frames = 144, url = output.appendingPathComponent("LastLight.png")
        var film = InstallAnimation(width:width,height:height,frames:frames)
        var w = World.nightPreview(seed:1206,homeland:.jiangnan)
        guard w.radio(.answer), w.radio(.depart(.tram)) else { throw SaveFailure.invalid }
        for _ in 0..<150 where w.listening?.phase == .outbound { w.stepRadio() }
        guard let s = w.listening, w.radio(.tune(s.frequency)) else { throw SaveFailure.invalid }
        for _ in 0..<4 { w.stepRadio() }
        var lens = LastLightCinema(), elapsed = 0
        func render(_ n: Int) throws -> CGImage {
            let step = Double(n)*5/12
            while elapsed < Int(step) { w.stepRadio(); elapsed += 1 }
            guard let story = w.listening, story.phase == .escort,
                let c = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,
                                  space:CGColorSpace(name:CGColorSpace.sRGB)!,
                                  bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)
            else { throw SaveFailure.invalid }
            let picture = lens.frame(story,time:Double(n)/12+1.5,fraction:step-Double(Int(step)),center:292)
            c.interpolationQuality = .none
            c.draw(picture.image(),in:CGRect(x:0,y:0,width:width,height:height))
            guard let shot = c.makeImage() else { throw CocoaError(.fileWriteUnknown) }
            return shot
        }
        var checks = [Int]()
        for n in 0..<frames {
            try autoreleasepool {
                let frame = try render(n)
                checks.append(try pixels(frame).hashValue)
                try film.add(frame,delay:n%3==0 ? 0.084 : 0.083,sparse:true)
            }
        }
        try film.finish(url)
        guard let reader = CGImageSourceCreateWithURL(url as CFURL,nil),
              CGImageSourceGetCount(reader)==frames else { throw CocoaError(.fileReadCorruptFile) }
        for n in 0..<frames {
            try autoreleasepool {
                guard let decoded = CGImageSourceCreateImageAtIndex(reader,n,nil),
                      decoded.width == width, decoded.height == height, try pixels(decoded).hashValue == checks[n]
                else { throw CocoaError(.fileReadCorruptFile) }
            }
        }
        print("PASS North Gate · \(frames) composited frames · 12 s × 2")
    }
}

extension InstallerArt {
    /// The same clock and team on three shores. Beneath the close-ups, a
    /// 1,008 pt Dock strip at backing scale 2, with no extra sky or window.
    static func rescueBays(at output: URL) throws {
        let width = 2_016, height = 480
        guard let g = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:0,
                                space:CGColorSpace(name:CGColorSpace.sRGB)!,
                                bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw CocoaError(.fileWriteUnknown) }
        g.interpolationQuality = .none
        g.setFillColor(CGColor(srgbRed:0.062,green:0.125,blue:0.13,alpha:1))
        g.fill(CGRect(x:0,y:0,width:width,height:height))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext:g,flipped:false)
        defer { NSGraphicsContext.restoreGraphicsState() }
        func label(_ text: String, _ x: Int, _ y: Int, _ size: Double, _ accent: Bool) {
            let attrs: [NSAttributedString.Key:Any] = [
                .font:NSFont.systemFont(ofSize:size,weight:accent ? .semibold : .regular),
                .foregroundColor:accent ? NSColor(srgbRed:1,green:0.83,blue:0.55,alpha:1) :
                    NSColor(srgbRed:0.78,green:0.84,blue:0.8,alpha:1)
            ]
            NSAttributedString(string:text,attributes:attrs).draw(at:NSPoint(x:x,y:y))
        }
        for (i,region) in [Homeland.jiangnan,.setouchi,.pacific].enumerated() {
            var w = World.nightPreview(seed:1206,homeland:region)
            guard w.radio(.answer), let signal = w.listening else { throw SaveFailure.invalid }
            let x = 672*i
            var camera = LastLightCinema()
            let city = camera.frame(signal,time:4.75)
            let crop = city.slice(45..<381)
            g.draw(crop.image(),in:CGRect(x:x,y:114,width:672,height:296))
            if i > 0 {
                g.setFillColor(CGColor(srgbRed:0.062,green:0.125,blue:0.13,alpha:1))
                g.fill(CGRect(x:x-3,y:114,width:6,height:296))
            }
            label(region.locality,x+28,426,30,true)
            if i == 0 {
                w.radio(.depart(.tram))
                for _ in 0..<150 where w.listening?.phase == .outbound { w.stepRadio() }
                if let channel = w.listening?.frequency { w.radio(.tune(channel)) }
                for _ in 0..<71 { w.stepRadio() }
                let viewport = Viewport(width:1_008,band:20)
                var input = SceneInput(time:39.4)
                input.groundOnly = true
                var strip = Strip()
                let band = strip.paint(w,in:viewport,input:input)
                guard band.width == width, band.height == 40 else { throw SaveFailure.invalid }
                g.setFillColor(CGColor(srgbRed:0.56,green:0.68,blue:0.64,alpha:1))
                g.fill(CGRect(x:0,y:0,width:width,height:46))
                g.draw(band.image(),in:CGRect(x:0,y:0,width:width,height:40))
            }
        }
        label("返程　/　江南",28,65,26,true)
        label("Dock   ·   20 pt   /   2×",1711,65,26,false)
        guard let sheet = g.makeImage() else { throw CocoaError(.fileWriteUnknown) }
        try savePNG(sheet,at:output.appendingPathComponent("LastLightBays.png"),scale:2)
        print("PASS three regional shelters and 1,008 × 20 pt Dock")
    }
}

extension InstallerArt {
    /// The opening, journey and return all come from a single seed. Fast
    /// cuts omit the long walks without rebuilding the world at an era.
    static func outage(at output: URL) throws {
        let width = 854, height = 404, count = 180
        let url = output.appendingPathComponent("Blackout.png")
        var movie = InstallAnimation(width:width,height:height,frames:count)
        var w = World.showcase(.orbital,seed:79,homeland:.jiangnan)
        for _ in 0..<1_529 { w.step(crises:.frequent) }
        guard w.expectsCrisis, w.nightWarning else { throw SaveFailure.invalid }
        let before = w
        var dock = Strip(), lens = LastLightCinema()
        let view = Viewport(artWidth:width,sky:0)
        var input = SceneInput(light:Light(hour:17.8))
        input.groundOnly = true
        let prior = dock.paint(w,in:view,input:input)
        w.step(crises:.frequent)
        guard w.listening?.cause == .runawayAI, w.era == .electric else { throw SaveFailure.invalid }
        let start = w.tick
        var last: Raster?
        var checks = [Int]()
        for n in 0..<count {
            let offset: Double
            switch n {
            case ..<18: offset = 0
            case ..<69: offset = Double(n-18)*44/50
            case ..<102: offset = 410+Double(n-69)*2.3
            case ..<122: offset = 1_845+Double(n-102)*8
            case ..<159: offset = 2_045+Double(n-122)*29/36
            default: offset = 2_075+Double(n-159)
            }
            while w.tick < start+Int(offset) { w.step(crises:.frequent) }
            guard w.isConsistent else { throw SaveFailure.invalid }
            input.time = Double(n)/12
            input.radioFraction = offset-Double(Int(offset))
            let under = n < 18 ? prior : dock.paint(w,in:view,input:input)
            if let signal = w.listening {
                last = lens.frame(signal,time:input.time,fraction:input.radioFraction,town:w,light:input.light)
            }
            guard let art = last else { throw SaveFailure.invalid }
            let title = n < 18 ? "北门站收到预警" : w.listening?.title ?? "灾后重建"
            let town = n < 18 ? before : w
            let time = "第 \(town.epoch) 纪　/　第 \(town.day) 日"
            let status = n < 18 ? "航天时代" : "航天时代  →  "+w.era.title
            let image = try autoreleasepool { () throws -> CGImage in
                guard let g = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:0,
                                       space:CGColorSpace(name:CGColorSpace.sRGB)!,
                                       bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)
                else { throw CocoaError(.fileWriteUnknown) }
                g.interpolationQuality = .none
                g.setFillColor(CGColor(srgbRed:0.08,green:0.16,blue:0.18,alpha:1))
                g.fill(CGRect(x:0,y:0,width:width,height:height))
                g.draw(art.image(),in:CGRect(x:0,y:108,width:width,height:296))
                g.draw(under.image(),in:CGRect(x:0,y:0,width:width,height:40))
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(cgContext:g,flipped:false)
                defer { NSGraphicsContext.restoreGraphicsState() }
                func label(_ value: String, at x: Int, accent: Bool = false) {
                    let attr: [NSAttributedString.Key:Any] = [
                        .font:NSFont.systemFont(ofSize:accent ? 21 : 17,weight:accent ? .semibold : .medium),
                        .foregroundColor:accent ? NSColor(srgbRed:1,green:0.79,blue:0.45,alpha:1) :
                                                  NSColor(srgbRed:0.83,green:0.91,blue:0.84,alpha:1)
                    ]
                    let line = NSAttributedString(string:value,attributes:attr)
                    line.draw(at:NSPoint(x:CGFloat(x)-(x == width-24 ? line.size().width : 0),y:77-line.size().height/2))
                }
                label(time,at:24)
                label(title,at:227,accent:true)
                label(status,at:width-24)
                guard let result = g.makeImage() else { throw CocoaError(.fileWriteUnknown) }
                return result
            }
            if [0,41,68,86,119,141,179].contains(n) {
                try savePNG(image,at:output.appendingPathComponent("Blackout-\(n).png"),scale:1)
            }
            checks.append(try pixels(image).hashValue)
            try movie.add(image,delay:n%3 == 0 ? 0.084 : 0.083,sparse:true)
        }
        try movie.finish(url)
        guard w.nightMemory?.ending == .lights, w.era == .electric, w.epoch == before.epoch,
              let reader = CGImageSourceCreateWithURL(url as CFURL,nil),
              CGImageSourceGetCount(reader) == count else { throw SaveFailure.invalid }
        for n in 0..<count {
            guard let decoded = CGImageSourceCreateImageAtIndex(reader,n,nil),
                  decoded.width == width, decoded.height == height, try pixels(decoded).hashValue == checks[n]
            else { throw SaveFailure.invalid }
        }
        print("PASS blackout, escort and restoration · \(count) frames · same epoch, 6 → 5")
    }
}
