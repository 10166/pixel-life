import AppKit
import Foundation
import ImageIO

extension InstallerArt {
    /// A silent, limited-loop drag demo for the download page. No click is
    /// issued and the mounted volume itself uses the static background only.
    static func installationGuide(still: CGImage, output: URL) throws {
        let w = spec.width, h = spec.height, count = 43
        let file = output.appendingPathComponent("Install.png")
        let app = URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
            .appendingPathComponent("build/一寸文明.app")
        let image = NSWorkspace.shared.icon(forFile:app.path)
        let cursor = NSCursor.dragCopy.image
        image.size = NSSize(width:spec.icon,height:spec.icon)
        var movie = InstallAnimation(width:w,height:h,frames:count)
        for i in 0..<count {
            let delay: Double = i == 0 ? 0.9 : i == count-1 ? 1.1 : i == count-6 ? 0.26 : 0.045
            let frame = try autoreleasepool { () throws -> CGImage in
                if i == 0 || i == count-1 { return still }
                guard let g = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,
                                        space:CGColorSpace(name:CGColorSpace.sRGB)!,
                                        bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)
                else { throw CocoaError(.fileWriteUnknown) }
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(cgContext:g,flipped:false)
                defer { NSGraphicsContext.restoreGraphicsState() }
                g.draw(still,in:CGRect(x:0,y:0,width:w,height:h))
                let t = min(1.0,max(0.0,Double(i-4)/32))
                let progress = t*t*(3-2*t)
                let fade = max(0,min(1,min(Double(i)/4,Double(count-1-i)/4)))
                let x = Double(spec.left)+progress*Double(spec.right-spec.left)
                let y = Double(h-spec.center)+sin(.pi*progress)*26
                if i > 29 {
                    let width = CGFloat(spec.icon+8)
                    let shape = NSBezierPath(roundedRect:.init(x:CGFloat(spec.right)-width/2,y:CGFloat(h-spec.center)-width/2,
                                                                width:width,height:width),xRadius:15,yRadius:15)
                    NSColor.white.withAlphaComponent(min(1,Double(i-29)/6)*fade*0.23).setFill()
                    shape.fill()
                }
                let size = CGFloat(spec.icon)-10*sin(.pi*progress)
                image.draw(in:.init(x:x-size/2,y:y-size/2,width:size,height:size),from:.zero,
                           operation:.sourceOver,fraction:0.69*fade)
                let pointer = NSRect(x:x+12,y:y-15-cursor.size.height,width:cursor.size.width,height:cursor.size.height)
                cursor.draw(in:pointer,from:.zero,operation:.sourceOver,fraction:fade)
                guard let cg = g.makeImage() else { throw CocoaError(.fileWriteUnknown) }
                return cg
            }
            try movie.add(frame,delay:delay)
        }
        try movie.finish(file)
        guard let check = CGImageSourceCreateWithURL(file as CFURL,nil),
              CGImageSourceGetCount(check) == count else { throw CocoaError(.fileWriteUnknown) }
        for i in 0..<count {
            guard let image = CGImageSourceCreateImageAtIndex(check,i,nil), image.width == w, image.height == h
                else { throw CocoaError(.fileReadCorruptFile) }
        }
        print("PASS installation demo \(count) frames · \(w) × \(h) · 2 loops")
    }
}
