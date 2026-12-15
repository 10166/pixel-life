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
