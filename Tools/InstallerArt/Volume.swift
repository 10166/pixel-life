import AppKit
import Foundation
import PixelArt
import WorldCore

extension Raster {
    // A small removable drive carrying the first camp. Keep the status diode
    // and the sky separate from the app's square icon, even at sidebar size.
    static func riverDisk() -> Raster {
        var art = Raster(width:128,height:128)
        for y in 10...56 {
            let corner = y<12 ? 5 : y<14 ? 3 : y<16 ? 1 : 0
            let inset = 8+corner+max(0,(y-27)/2)
            let colors: Ink
            switch y {
            case 10: colors = 0x162235
            case 11: colors = 0x354259
            case 12..<25: colors = blend(0x334659,0x8f9fb2,by:Double(y-12)/13)
            case 25: colors=0xd8e5e0
            case 26: colors=0xffffff
            case 27: colors=0xb0cdd4
            default: colors=0x486879
            }
            art.rect(inset,y,128-2*inset,1,colors)
            if y>=14 && y<25 {
                art.rect(inset,y,2,1,0x425365)
                art.rect(126-inset,y,2,1,0x3b5361)
            }
        }
        art.box(17,16,54,6,0x152637,0x98a6ad)
        art.rect(18,16,52,1,0xadbfc8)
        for x in stride(from:78,to:94,by:3) { art.rect(x,17,1,4,0x283549) }
        art.box(100,16,11,6,0x7edb8a,0x283a43)
        art.rect(102,18,7,3,0xa0ff89)
        art.rect(104,20,3,1,0xfaffd3)
        var dice = Dice(seed:1339)
        for y in 28...52 {
            let x = 12+(y-28)/2
            art.rect(x,y,128-x*2,1,blend(0x196082,0x4aada5,by:Double(y-28)/24))
            for _ in 0..<4 {
                let v = x+dice.pick(118-2*x)
                art.rect(v,y,dice.pick(5)+2,1,dice.pick(3) == 0 ? 0x7ad7c5 : 0x285579)
            }
        }
        for x in 13...114 {
            let slope = max(0,17-abs(x-64)/3)
            let height = 50+slope/3
            art.rect(x,height-10,1,10,0x4f493b)
            art.rect(x,height-9,1,3,0x925841)
            art.rect(x,height-4,1,4,0x4a8748)
            art.rect(x,height,1,2+dice.pick(3),0xbada54)
        }
        art.fir(26,54,42)
        art.fir(101,54,30)
        art.stamp(Structure.tent.sprite(variant:1,phase:3).illuminated(),x:-13,y:55,scale:2)
        art.stamp(Raster.sheep(phase:2,bell:true).illuminated(),x:68,y:49,scale:2)
        art.satellite(88,102)
        art.spark(36,104,size:3,color:0xffb93d)
        art.spark(104,87,size:2,color:0xffde66)
        art.spark(13,77,size:1,color:0xffbb4d)
        return art
    }
}

func diskIcon(at root: URL) throws {
    let icon = Raster.riverDisk().image()
    let folder = root.appendingPathComponent("Volume.iconset",isDirectory:true)
    try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
    for side in [16,32,128,256,512] {
        for scale in [1,2] {
            let width = side*scale
            let suffix = scale == 1 ? "" : "@2x"
            let dest = folder.appendingPathComponent("icon_\(side)x\(side)\(suffix).png")
            guard let context = CGContext(data:nil,width:width,height:width,bitsPerComponent:8,bytesPerRow:0,
                                          space:CGColorSpace(name:CGColorSpace.sRGB)!,
                                          bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)
            else { throw CocoaError(.fileWriteUnknown) }
            context.interpolationQuality = width >= 128 ? .none : .high
            context.draw(icon,in:CGRect(x:0,y:0,width:width,height:width))
            guard let rendered = context.makeImage() else { throw CocoaError(.fileWriteUnknown) }
            try savePNG(rendered,at:dest,scale:scale)
        }
    }
}
