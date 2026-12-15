import IOSurface
import QuartzCore
import PixelArt

/// macOS can retain a submitted surface across several display refreshes. Never
/// write into either the last frame or a surface still in use by WindowServer.
/// The pool is local to one layer and is discarded on bounds changes.
@MainActor
final class FrameSurfaces {
    private var surfaces: [IOSurfaceRef] = []
    private var last: IOSurfaceID = 0
    private var width = 0
    private var height = 0
    private var contour: EdgeMap?
    private var metal: MetalContours?

    static func allocate(width: Int, height: Int) -> IOSurfaceRef? {
        let properties: [CFString:Int] = [
            kIOSurfaceWidth:width, kIOSurfaceHeight:height,
            kIOSurfaceBytesPerElement:4, kIOSurfacePixelFormat:0x42475241 // BGRA
        ]
        return IOSurfaceCreate(properties as CFDictionary)
    }

    func publish(_ raster: Raster, to layer: CALayer) {
        // A pending GPU callback holds only a weak reference. Dropping the
        // renderer here prevents stale enhanced frames on preference changes.
        metal = nil
        if let surface = prepare(raster) {
            layer.contents = surface
        } else {
            // A skipped compositor cycle or allocation failure does not block the sim.
            layer.contents = raster.image(display:true)
        }
    }

    func publishEnhanced(_ raster: Raster, width w: Int, height h: Int, to layer: CALayer) {
        guard w >= 3, h >= 3 else { publish(raster,to:layer); return }
        if metal == nil { metal = MetalContours() }
        if metal?.submit(raster,width:w,height:h,to:layer) == true { return }
        if contour?.width != w || contour?.height != h ||
           contour?.sourceWidth != raster.width || contour?.sourceHeight != raster.height {
            contour = EdgeMap(raster,width:w,height:h)
        }
        if let surface = prepare(raster,enhance:contour) {
            layer.contents = surface
        } else {
            layer.contents = raster.emphasized(width:w,height:h).image(display:true)
        }
    }

    func prepare(_ raster: Raster, enhance: EdgeMap? = nil) -> IOSurfaceRef? {
        let w = enhance?.width ?? raster.width, h = enhance?.height ?? raster.height
        if width != w || height != h {
            surfaces.removeAll()
            last = 0
            width = w
            height = h
        }
        let surface: IOSurfaceRef
        if let available = surfaces.first(where:{ IOSurfaceGetID($0) != last && !IOSurfaceIsInUse($0) }) {
            surface = available
        } else if surfaces.count < 3 {
            guard let buffer = Self.allocate(width:width,height:height) else { return nil }
            surface = buffer
            surfaces.append(surface)
        } else { return nil }
        guard IOSurfaceLock(surface, .avoidSync, nil) == 0 else { return nil }
        let id = IOSurfaceGetID(surface)
        let row = width * MemoryLayout<Ink>.stride
        let stride = IOSurfaceGetBytesPerRow(surface)
        let destination = IOSurfaceGetBaseAddress(surface)
        if let enhance {
            let pitch = stride/MemoryLayout<Ink>.stride
            let count = pitch*height
            let pixels = destination.bindMemory(to:Ink.self,capacity:count)
            enhance.draw(raster,into:UnsafeMutableBufferPointer(start:pixels,count:count),stride:pitch)
        } else {
            raster.pixels.withUnsafeBytes { source in
                guard let base = source.baseAddress else { return }
                if row == stride {
                    destination.copyMemory(from:base,byteCount:source.count)
                } else {
                    for y in 0..<height {
                        destination.advanced(by:y*stride).copyMemory(from:base.advanced(by:y*row),byteCount:row)
                    }
                }
            }
        }
        guard IOSurfaceUnlock(surface, [], nil) == 0 else { return nil }
        last = id
        return surface
    }
}
