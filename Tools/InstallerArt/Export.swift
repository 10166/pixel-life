import AppKit
import Foundation
import ImageIO
import PixelArt
import UniformTypeIdentifiers

struct Layout: Encodable {
    let width = 760, height = 480
    let left = 188, right = 572, center = 203
    let icon = 112, label = 14
}

func savePNG(_ image: CGImage, at url: URL, scale: Int) throws {
    guard let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString,1,nil)
    else { throw CocoaError(.fileWriteUnknown) }
    let metadata = [kCGImagePropertyDPIWidth:72*scale, kCGImagePropertyDPIHeight:72*scale] as CFDictionary
    CGImageDestinationAddImage(file,image,metadata)
    guard CGImageDestinationFinalize(file) else { throw CocoaError(.fileWriteUnknown) }
}

@main @MainActor
enum InstallerArt {
    static let spec = Layout()

    static func drawText(_ value: String, x: Int, top: Int, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
        let style: [NSAttributedString.Key:Any] = [
            .font:NSFont.systemFont(ofSize:size,weight:weight),.foregroundColor:color
        ]
        let string = NSAttributedString(string:value,attributes:style)
        let bounds = string.size()
        string.draw(at:NSPoint(x:CGFloat(x)-ceil(bounds.width/2),y:CGFloat(spec.height-top)-ceil(bounds.height/2)))
    }

    static func scene(frame: Int) -> Raster {
        var art = Raster(width:380,height:240)
        art.dawnSky(frame:frame)
        art.coast()
        art.northGate()
        art.viaduct(frame)
        art.life(frame)
        art.water(frame)
        art.eaves()
        art.caption()
        art.path(frame)
        return art
    }

    static func draw(_ art: Raster, scale: Int, icons: Bool) throws -> CGImage {
        let w = spec.width, h = spec.height
        guard let context = CGContext(data:nil,width:w*scale,height:h*scale,bitsPerComponent:8,bytesPerRow:0,
                                      space:CGColorSpace(name:CGColorSpace.sRGB)!,
                                      bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw CocoaError(.fileWriteUnknown) }
        context.scaleBy(x:CGFloat(scale),y:CGFloat(scale))
        context.interpolationQuality = .none
        context.draw(art.image(),in:CGRect(x:0,y:0,width:w,height:h))
        let word = Raster.lettering
        var shadow = Raster(width:word.width,height:word.height)
        for y in 0..<word.height {
            for x in 0..<word.width where word.read(x,y) != 0 { shadow.dot(x,y,0x0b1e36) }
        }
        context.draw(shadow.image(),in:CGRect(x:266,y:h-80,width:228,height:48))
        context.draw(word.image(),in:CGRect(x:266,y:h-77,width:228,height:48))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext:context,flipped:false)
        defer { NSGraphicsContext.restoreGraphicsState() }
        let text = "拖到「应用程序」"
        drawText(text,x:spec.width/2,top:237,size:15,weight:.medium,color:.black.withAlphaComponent(0.22))
        drawText(text,x:spec.width/2,top:236,size:15,weight:.medium,
                 color:NSColor(srgbRed:1,green:0.965,blue:0.84,alpha:1))
        if icons {
            // Documentation only. The disk image always uses real Finder icons.
            let file = URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
                .appendingPathComponent("build/一寸文明.app")
            let workspace = NSWorkspace.shared
            for (x,name,image) in [
                (spec.left,"一寸文明",workspace.icon(forFile:file.path)),
                (spec.right,"Applications",workspace.icon(forFile:"/Applications"))
            ] {
                let rect = NSRect(x:x-spec.icon/2,y:h-spec.center-spec.icon/2,width:spec.icon,height:spec.icon)
                image.size = rect.size
                NSGraphicsContext.current?.imageInterpolation = .high
                image.draw(in:rect)
                let labelY = spec.center+spec.icon/2+13
                drawText(name,x:x,top:labelY+1,size:14,weight:.medium,color:.black.withAlphaComponent(0.45))
                drawText(name,x:x,top:labelY,size:14,weight:.medium,color:.white)
            }
        }
        guard let image = context.makeImage() else { throw CocoaError(.fileWriteUnknown) }
        return image
    }

    static func main() throws {
        let cwd = URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
        if CommandLine.arguments.contains("--highlights") {
            let gallery = cwd.appendingPathComponent("build/Gallery",isDirectory:true)
            try FileManager.default.createDirectory(at:gallery,withIntermediateDirectories:true)
            try festivities(at:gallery)
            try longWalk(at:gallery)
            try outage(at:gallery)
            try rescueBays(at:gallery)
            return
        }
        let output = cwd.appendingPathComponent(".build/Installer",isDirectory:true)
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        let art = scene(frame:0)
        try diskIcon(at:output)
        for n in [1,2] {
            let suffix = n == 1 ? "" : "@2x"
            for preview in [false,true] {
                let result = try draw(art,scale:n,icons:preview)
                if preview && n == 1 { try installationGuide(still:result,output:output) }
                try savePNG(result,at:output.appendingPathComponent((preview ? "Preview" : "Background")+suffix+".png"),scale:n)
            }
        }
        try JSONEncoder().encode(spec).write(to:output.appendingPathComponent("Layout.json"))
        print("PASS \(spec.width) × \(spec.height) pt, 1× and 2× · \(output.path)")
    }
}
