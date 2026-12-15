import Foundation
import CoreGraphics
import ImageIO
import PixelArt
import UniformTypeIdentifiers

func makeIcon() {
    let folder = URL(fileURLWithPath:".build/AppIcon.iconset",isDirectory:true)
    try! FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
    let art = Raster.emblem().image()
    for n in [16,32,128,256,512] {
        for scale in [1,2] {
            let px = n*scale
            let bitmap = CGContext(data:nil,width:px,height:px,bitsPerComponent:8,bytesPerRow:px*4,
                                   space:CGColorSpace(name:CGColorSpace.sRGB)!,
                                   bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
            bitmap.interpolationQuality = px >= 128 ? .none : .high
            bitmap.draw(art,in:CGRect(x:0,y:0,width:px,height:px))
            let target = folder.appendingPathComponent("icon_\(n)x\(n)\(scale == 1 ? "" : "@2x").png")
            let dest = CGImageDestinationCreateWithURL(target as CFURL,UTType.png.identifier as CFString,1,nil)!
            CGImageDestinationAddImage(dest, bitmap.makeImage()!, nil)
            precondition(CGImageDestinationFinalize(dest))
        }
    }
}
